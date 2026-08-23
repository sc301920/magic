package com.travelalbum.service.poster;

import com.travelalbum.api.dto.PosterDtos.PosterQuotaResponse;
import com.travelalbum.api.dto.PosterDtos.PurchaseCreditsResponse;
import com.travelalbum.api.exception.ApiException;
import com.travelalbum.domain.entity.AiPostcardCreditLedger;
import com.travelalbum.domain.entity.AiPostcardQuotaUsage;
import com.travelalbum.domain.entity.SubscriptionPlanEntity;
import com.travelalbum.domain.entity.UserAiPostcardCredits;
import com.travelalbum.domain.entity.UserSubscriptionEntity;
import com.travelalbum.domain.repository.AiPostcardCreditLedgerRepository;
import com.travelalbum.domain.repository.AiPostcardQuotaUsageRepository;
import com.travelalbum.domain.repository.SubscriptionPlanRepository;
import com.travelalbum.domain.repository.UserAiPostcardCreditsRepository;
import com.travelalbum.domain.repository.UserSubscriptionRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.YearMonth;
import java.time.ZoneId;
import java.util.UUID;

/**
 * AI 明信片配额：Free 终身 1 张；Pro 20/月；Max 100/月；加购包优先于套餐耗尽后使用。
 */
@Service
public class PosterQuotaService {

    public static final int PACK_SIZE = 10;
    public static final ZoneId ZONE = ZoneId.of("Asia/Shanghai");

    private final UserSubscriptionRepository subscriptionRepository;
    private final SubscriptionPlanRepository planRepository;
    private final AiPostcardQuotaUsageRepository usageRepository;
    private final UserAiPostcardCreditsRepository creditsRepository;
    private final AiPostcardCreditLedgerRepository ledgerRepository;

    public PosterQuotaService(
            UserSubscriptionRepository subscriptionRepository,
            SubscriptionPlanRepository planRepository,
            AiPostcardQuotaUsageRepository usageRepository,
            UserAiPostcardCreditsRepository creditsRepository,
            AiPostcardCreditLedgerRepository ledgerRepository) {
        this.subscriptionRepository = subscriptionRepository;
        this.planRepository = planRepository;
        this.usageRepository = usageRepository;
        this.creditsRepository = creditsRepository;
        this.ledgerRepository = ledgerRepository;
    }

    @Transactional(readOnly = true)
    public PosterQuotaResponse getQuota(UUID userId) {
        TierContext ctx = resolveTier(userId);
        int used = usageRepository.findByUserIdAndPeriodKey(userId, ctx.periodKey())
                .map(AiPostcardQuotaUsage::getUsedCount)
                .orElse(0);
        int credit = creditsRepository.findById(userId)
                .map(UserAiPostcardCredits::getBalance)
                .orElse(0);
        int planRemaining = Math.max(0, ctx.limit() - used);
        int total = planRemaining + credit;
        return new PosterQuotaResponse(
                ctx.tier(),
                ctx.periodKey(),
                ctx.limit(),
                used,
                planRemaining,
                credit,
                total,
                total > 0
        );
    }

    /**
     * 扣减 1 次：优先套餐额度，其次加购余额。
     * @return plan | credit
     */
    @Transactional
    public String consumeOne(UUID userId) {
        TierContext ctx = resolveTier(userId);
        AiPostcardQuotaUsage usage = usageRepository
                .findByUserIdAndPeriodKey(userId, ctx.periodKey())
                .orElseGet(() -> {
                    AiPostcardQuotaUsage u = new AiPostcardQuotaUsage();
                    u.setUserId(userId);
                    u.setPeriodKey(ctx.periodKey());
                    u.setUsedCount(0);
                    return u;
                });
        if (usage.getUsedCount() < ctx.limit()) {
            usage.setUsedCount(usage.getUsedCount() + 1);
            usageRepository.save(usage);
            return "plan";
        }

        UserAiPostcardCredits credits = creditsRepository.findById(userId)
                .orElseThrow(() -> new ApiException(
                        "quota_exceeded",
                        "AI 明信片次数已用完，可升级会员或购买加购包",
                        HttpStatus.PAYMENT_REQUIRED));
        if (credits.getBalance() <= 0) {
            throw new ApiException(
                    "quota_exceeded",
                    "AI 明信片次数已用完，可升级会员或购买加购包",
                    HttpStatus.PAYMENT_REQUIRED);
        }
        credits.setBalance(credits.getBalance() - 1);
        creditsRepository.save(credits);

        AiPostcardCreditLedger ledger = new AiPostcardCreditLedger();
        ledger.setUserId(userId);
        ledger.setDelta(-1);
        ledger.setReason("consume");
        ledgerRepository.save(ledger);
        return "credit";
    }

    @Transactional
    public void refundOne(UUID userId, String quotaSource) {
        if ("credit".equals(quotaSource)) {
            UserAiPostcardCredits credits = creditsRepository.findById(userId).orElseGet(() -> {
                UserAiPostcardCredits c = new UserAiPostcardCredits();
                c.setUserId(userId);
                c.setBalance(0);
                return c;
            });
            credits.setBalance(credits.getBalance() + 1);
            creditsRepository.save(credits);
            AiPostcardCreditLedger ledger = new AiPostcardCreditLedger();
            ledger.setUserId(userId);
            ledger.setDelta(1);
            ledger.setReason("refund");
            ledgerRepository.save(ledger);
            return;
        }
        if ("plan".equals(quotaSource)) {
            TierContext ctx = resolveTier(userId);
            usageRepository.findByUserIdAndPeriodKey(userId, ctx.periodKey()).ifPresent(usage -> {
                if (usage.getUsedCount() > 0) {
                    usage.setUsedCount(usage.getUsedCount() - 1);
                    usageRepository.save(usage);
                }
            });
        }
    }

    /** 演示加购：每包 10 张。正式环境应接支付回调。 */
    @Transactional
    public PurchaseCreditsResponse purchasePack(UUID userId, int packCount) {
        if (packCount < 1 || packCount > 20) {
            throw new ApiException("validation_error", "加购包数量无效", HttpStatus.BAD_REQUEST);
        }
        int added = packCount * PACK_SIZE;
        UserAiPostcardCredits credits = creditsRepository.findById(userId).orElseGet(() -> {
            UserAiPostcardCredits c = new UserAiPostcardCredits();
            c.setUserId(userId);
            c.setBalance(0);
            return c;
        });
        credits.setBalance(credits.getBalance() + added);
        creditsRepository.save(credits);

        AiPostcardCreditLedger ledger = new AiPostcardCreditLedger();
        ledger.setUserId(userId);
        ledger.setDelta(added);
        ledger.setReason("purchase_pack");
        ledger.setExternalTxnId("manual-" + UUID.randomUUID());
        ledgerRepository.save(ledger);
        return new PurchaseCreditsResponse(added, credits.getBalance());
    }

    /** 管理后台：设置当前周期已用次数（0 ~ limit） */
    @Transactional
    public PosterQuotaResponse adminSetUsedCount(UUID userId, int usedCount) {
        if (usedCount < 0) {
            throw new ApiException("validation_error", "已用次数不能为负", HttpStatus.BAD_REQUEST);
        }
        TierContext ctx = resolveTier(userId);
        if (usedCount > ctx.limit()) {
            throw new ApiException(
                    "validation_error",
                    "已用次数不能超过套餐限额 " + ctx.limit(),
                    HttpStatus.BAD_REQUEST);
        }
        AiPostcardQuotaUsage usage = usageRepository
                .findByUserIdAndPeriodKey(userId, ctx.periodKey())
                .orElseGet(() -> {
                    AiPostcardQuotaUsage u = new AiPostcardQuotaUsage();
                    u.setUserId(userId);
                    u.setPeriodKey(ctx.periodKey());
                    u.setUsedCount(0);
                    return u;
                });
        usage.setUsedCount(usedCount);
        usageRepository.save(usage);
        return getQuota(userId);
    }

    private TierContext resolveTier(UUID userId) {
        UserSubscriptionEntity sub = subscriptionRepository.findByUser_Id(userId).orElse(null);
        String tier = "free";
        if (sub != null
                && ("active".equals(sub.getStatus()) || "trialing".equals(sub.getStatus()))
                && sub.getTier() != null) {
            tier = sub.getTier();
        }
        SubscriptionPlanEntity plan = planRepository.findById(tier)
                .orElseGet(() -> planRepository.findById("free").orElseThrow());
        int limit = plan.getAiPostcardMonthlyLimit();
        if (limit <= 0) {
            limit = defaultLimit(tier);
        }
        String periodKey = isFreeTier(tier) ? "lifetime" : YearMonth.now(ZONE).toString();
        return new TierContext(tier, periodKey, limit);
    }

    private static boolean isFreeTier(String tier) {
        return tier == null || "free".equalsIgnoreCase(tier);
    }

    private static int defaultLimit(String tier) {
        return switch (tier) {
            case "pro" -> 20;
            case "max", "explorer" -> 100;
            default -> 1;
        };
    }

    private record TierContext(String tier, String periodKey, int limit) {}
}
