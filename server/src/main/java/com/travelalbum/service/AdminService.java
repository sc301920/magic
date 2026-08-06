package com.travelalbum.service;

import com.travelalbum.api.dto.AdminDtos.*;
import com.travelalbum.api.dto.HelpDtos.HelpFaqItem;
import com.travelalbum.api.dto.HelpDtos.HelpFaqResponse;
import com.travelalbum.api.dto.HelpDtos.HelpFaqSection;
import com.travelalbum.api.exception.ApiException;
import com.travelalbum.domain.entity.HelpArticle;
import com.travelalbum.domain.entity.Location;
import com.travelalbum.domain.entity.LocationPhoto;
import com.travelalbum.domain.entity.Profile;
import com.travelalbum.domain.entity.SubscriptionPayment;
import com.travelalbum.domain.entity.SubscriptionPlanEntity;
import com.travelalbum.domain.entity.UserFeedback;
import com.travelalbum.domain.entity.UserSubscriptionEntity;
import com.travelalbum.domain.repository.HelpArticleRepository;
import com.travelalbum.domain.repository.LocationPhotoRepository;
import com.travelalbum.domain.repository.LocationRepository;
import com.travelalbum.domain.repository.ProfileRepository;
import com.travelalbum.domain.repository.SubscriptionPaymentRepository;
import com.travelalbum.domain.repository.SubscriptionPlanRepository;
import com.travelalbum.domain.repository.UserFeedbackRepository;
import com.travelalbum.domain.repository.UserSubscriptionRepository;
import com.travelalbum.security.JwtService;
import com.travelalbum.util.PhoneUtils;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.file.Path;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
public class AdminService {

    private final ProfileRepository profileRepository;
    private final SubscriptionPaymentRepository paymentRepository;
    private final HelpArticleRepository helpArticleRepository;
    private final UserFeedbackRepository feedbackRepository;
    private final SubscriptionPlanRepository planRepository;
    private final LocationPhotoRepository photoRepository;
    private final LocationRepository locationRepository;
    private final UserSubscriptionRepository subscriptionRepository;
    private final AvatarStorageService avatarStorageService;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final FeedbackService feedbackService;

    public AdminService(
            ProfileRepository profileRepository,
            SubscriptionPaymentRepository paymentRepository,
            HelpArticleRepository helpArticleRepository,
            UserFeedbackRepository feedbackRepository,
            SubscriptionPlanRepository planRepository,
            LocationPhotoRepository photoRepository,
            LocationRepository locationRepository,
            UserSubscriptionRepository subscriptionRepository,
            AvatarStorageService avatarStorageService,
            PasswordEncoder passwordEncoder,
            JwtService jwtService,
            FeedbackService feedbackService) {
        this.profileRepository = profileRepository;
        this.paymentRepository = paymentRepository;
        this.helpArticleRepository = helpArticleRepository;
        this.feedbackRepository = feedbackRepository;
        this.planRepository = planRepository;
        this.photoRepository = photoRepository;
        this.locationRepository = locationRepository;
        this.subscriptionRepository = subscriptionRepository;
        this.avatarStorageService = avatarStorageService;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.feedbackService = feedbackService;
    }

    @Transactional(readOnly = true)
    public AdminLoginResponse login(AdminLoginRequest req) {
        String phoneE164 = PhoneUtils.toE164(req.phone(), req.countryCode() == null ? "CN" : req.countryCode());
        Profile profile = profileRepository.findByPhoneE164(phoneE164)
                .orElseThrow(() -> new ApiException("otp_invalid", "账号不存在", HttpStatus.UNAUTHORIZED));
        if (!profile.isAdmin()) {
            throw new ApiException("forbidden", "非管理员账号", HttpStatus.FORBIDDEN);
        }
        if (profile.isDisabled()) {
            throw new ApiException("account_disabled", "账号已被禁用", HttpStatus.FORBIDDEN);
        }
        if (!profile.hasPassword() || !passwordEncoder.matches(req.password(), profile.getPasswordHash())) {
            throw new ApiException("otp_invalid", "密码错误", HttpStatus.UNAUTHORIZED);
        }
        String token = jwtService.createAccessToken(profile.getId(), profile.getRole());
        return new AdminLoginResponse(
                token,
                jwtService.accessTtlSeconds(),
                new AdminUserBrief(
                        profile.getId().toString(),
                        profile.getPhoneE164(),
                        profile.getDisplayName(),
                        profile.getRole()));
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminUserItem> listUsers(String keyword, String role, int page, int size) {
        Page<Profile> result = profileRepository.search(
                blankToNull(keyword),
                blankToNull(role),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        List<Profile> profiles = result.getContent();
        List<UUID> ids = profiles.stream().map(Profile::getId).toList();

        Map<UUID, Integer> cityCounts = new HashMap<>();
        Map<UUID, String> tiers = new HashMap<>();
        if (!ids.isEmpty()) {
            for (Object[] row : locationRepository.countVisitedGroupedByUserIds(ids)) {
                cityCounts.put((UUID) row[0], ((Number) row[1]).intValue());
            }
            for (UserSubscriptionEntity sub : subscriptionRepository.findByUser_IdIn(ids)) {
                tiers.put(sub.getUser().getId(), sub.getTier());
            }
        }

        List<AdminUserItem> items = profiles.stream()
                .map(p -> toUserItem(
                        p,
                        cityCounts.getOrDefault(p.getId(), 0),
                        tiers.getOrDefault(p.getId(), "free")))
                .toList();
        return new PageResponse<>(
                items,
                result.getNumber(),
                result.getSize(),
                result.getTotalElements(),
                result.getTotalPages());
    }

    @Transactional
    public AdminUserItem updateUser(UUID id, UpdateUserRequest req) {
        Profile profile = profileRepository.findById(id)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        if (req.displayName() != null && !req.displayName().isBlank()) {
            profile.setDisplayName(req.displayName().trim());
        }
        if (req.role() != null && !req.role().isBlank()) {
            String nextRole = req.role().trim().toUpperCase();
            if (!"USER".equals(nextRole) && !"ADMIN".equals(nextRole)) {
                throw new ApiException("validation_error", "角色仅支持 USER/ADMIN", HttpStatus.BAD_REQUEST);
            }
            profile.setRole(nextRole);
        }
        if (req.disabled() != null) {
            profile.setDisabled(req.disabled());
        }
        int cityCount = (int) locationRepository.countByUser_IdAndDeletedAtIsNullAndStatus(id, "visited");
        String tier = subscriptionRepository.findByUser_Id(id)
                .map(UserSubscriptionEntity::getTier)
                .orElse("free");
        return toUserItem(profile, cityCount, tier);
    }

    @Transactional(readOnly = true)
    public Path resolveUserAvatar(UUID userId) {
        Profile profile = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        if (profile.getAvatarUrl() == null || profile.getAvatarUrl().isBlank()) {
            throw new ApiException("not_found", "头像不存在", HttpStatus.NOT_FOUND);
        }
        return avatarStorageService.resolveUserAvatar(userId);
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminOrderItem> listOrders(String status, String keyword, int page, int size) {
        Page<SubscriptionPayment> result = paymentRepository.search(
                blankToNull(status),
                blankToNull(keyword),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toOrderItem);
    }

    @Transactional(readOnly = true)
    public List<HelpArticleItem> listHelpArticles(boolean publishedOnly) {
        List<HelpArticle> list = publishedOnly
                ? helpArticleRepository.findAllPublishedOrdered()
                : helpArticleRepository.findAllByOrderBySortOrderAscCreatedAtAsc();
        return list.stream().map(this::toHelpItem).toList();
    }

    @Transactional(readOnly = true)
    public HelpFaqResponse publicFaqs() {
        List<HelpArticle> articles = helpArticleRepository.findAllPublishedOrdered();
        Map<String, List<HelpFaqItem>> grouped = new LinkedHashMap<>();
        Instant latest = null;
        for (HelpArticle a : articles) {
            grouped.computeIfAbsent(a.getSection(), k -> new ArrayList<>())
                    .add(new HelpFaqItem(
                            a.getId().toString(),
                            a.getSection(),
                            a.getQuestion(),
                            a.getAnswer(),
                            a.getSortOrder()));
            if (latest == null || (a.getUpdatedAt() != null && a.getUpdatedAt().isAfter(latest))) {
                latest = a.getUpdatedAt();
            }
        }
        List<HelpFaqSection> sections = grouped.entrySet().stream()
                .map(e -> new HelpFaqSection(e.getKey(), e.getValue()))
                .toList();
        return new HelpFaqResponse(sections, latest);
    }

    @Transactional
    public HelpArticleItem createHelp(UpsertHelpArticleRequest req) {
        HelpArticle article = new HelpArticle();
        applyHelp(article, req);
        helpArticleRepository.save(article);
        return toHelpItem(article);
    }

    @Transactional
    public HelpArticleItem updateHelp(UUID id, UpsertHelpArticleRequest req) {
        HelpArticle article = helpArticleRepository.findById(id)
                .orElseThrow(() -> new ApiException("not_found", "帮助条目不存在", HttpStatus.NOT_FOUND));
        applyHelp(article, req);
        return toHelpItem(article);
    }

    @Transactional
    public void deleteHelp(UUID id) {
        if (!helpArticleRepository.existsById(id)) {
            throw new ApiException("not_found", "帮助条目不存在", HttpStatus.NOT_FOUND);
        }
        helpArticleRepository.deleteById(id);
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminFeedbackItem> listFeedbacks(String status, String keyword, int page, int size) {
        Page<UserFeedback> result = feedbackRepository.search(
                blankToNull(status),
                blankToNull(keyword),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toFeedbackItem);
    }

    @Transactional
    public AdminFeedbackItem replyFeedback(UUID id, ReplyFeedbackRequest req) {
        feedbackService.replyAsStaff(
                id,
                new com.travelalbum.api.dto.FeedbackDtos.ReplyFeedbackRequest(req.reply()));
        UserFeedback feedback = feedbackRepository.findById(id)
                .orElseThrow(() -> new ApiException("not_found", "反馈不存在", HttpStatus.NOT_FOUND));
        return toFeedbackItem(feedback);
    }

    @Transactional(readOnly = true)
    public List<AdminPlanItem> listPlans() {
        return planRepository.findAll().stream().map(this::toPlanItem).toList();
    }

    @Transactional
    public AdminPlanItem updatePlan(String tier, UpsertPlanRequest req) {
        SubscriptionPlanEntity plan = planRepository.findById(tier)
                .orElseThrow(() -> new ApiException("not_found", "套餐不存在", HttpStatus.NOT_FOUND));
        if (req.name() != null && !req.name().isBlank()) {
            plan.setName(req.name().trim());
        }
        if (req.tagline() != null) {
            plan.setTagline(req.tagline());
        }
        if (req.yearlyPriceCents() != null) {
            plan.setYearlyPriceCents(req.yearlyPriceCents());
        }
        if (req.monthlyPriceCents() != null) {
            plan.setMonthlyPriceCents(req.monthlyPriceCents());
        }
        if (req.originalYearlyPriceCents() != null) {
            plan.setOriginalYearlyPriceCents(req.originalYearlyPriceCents());
        }
        if (req.maxAlbums() != null) {
            plan.setMaxAlbums(req.maxAlbums() < 0 ? null : req.maxAlbums());
        }
        if (req.maxPhotosPerLocation() != null) {
            plan.setMaxPhotosPerLocation(req.maxPhotosPerLocation() < 0 ? null : req.maxPhotosPerLocation());
        }
        if (req.cloudBackup() != null) {
            plan.setCloudBackup(req.cloudBackup());
        }
        if (req.posterTemplates() != null) {
            plan.setPosterTemplates(req.posterTemplates());
        }
        if (req.aiTravelSummary() != null) {
            plan.setAiTravelSummary(req.aiTravelSummary());
        }
        if (req.collaborationMapMembers() != null) {
            plan.setCollaborationMapMembers(req.collaborationMapMembers() < 0 ? null : req.collaborationMapMembers());
        }
        if (req.supportsTrial() != null) {
            plan.setSupportsTrial(req.supportsTrial());
        }
        if (req.trialDays() != null) {
            plan.setTrialDays(req.trialDays());
        }
        if (req.active() != null) {
            plan.setActive(req.active());
        }
        return toPlanItem(plan);
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminPhotoItem> listPhotos(String status, String keyword, int page, int size) {
        Page<LocationPhoto> result = photoRepository.searchForModeration(
                blankToNull(status),
                blankToNull(keyword),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toPhotoItem);
    }

    @Transactional
    public AdminPhotoItem moderatePhoto(UUID id, ModeratePhotoRequest req) {
        LocationPhoto photo = photoRepository.findById(id)
                .filter(p -> p.getDeletedAt() == null)
                .orElseThrow(() -> new ApiException("not_found", "照片不存在", HttpStatus.NOT_FOUND));
        String status = req.status().trim().toUpperCase();
        if (!List.of("PASS", "PENDING", "BLOCK").contains(status)) {
            throw new ApiException("validation_error", "状态仅支持 PASS/PENDING/BLOCK", HttpStatus.BAD_REQUEST);
        }
        photo.setModerationStatus(status);
        photo.setModerationReason(req.reason() == null || req.reason().isBlank()
                ? ("人工审核：" + status)
                : req.reason().trim());
        return toPhotoItem(photo);
    }

    @Transactional(readOnly = true)
    public LocationPhoto requirePhoto(UUID id) {
        return photoRepository.findById(id)
                .filter(p -> p.getDeletedAt() == null)
                .orElseThrow(() -> new ApiException("not_found", "照片不存在", HttpStatus.NOT_FOUND));
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminTravelItem> listTravels(UUID userId, String status, String keyword, int page, int size) {
        Page<Location> result = locationRepository.searchAdmin(
                userId,
                blankToNull(status),
                blankToNull(keyword),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toTravelItem);
    }

    private void applyHelp(HelpArticle article, UpsertHelpArticleRequest req) {
        article.setSection(req.section().trim());
        article.setQuestion(req.question().trim());
        article.setAnswer(req.answer().trim());
        article.setSortOrder(req.sortOrder() == null ? 0 : req.sortOrder());
        article.setPublished(req.published() == null || req.published());
    }

    private AdminUserItem toUserItem(Profile p, int cityCount, String subscriptionTier) {
        boolean hasAvatar = p.getAvatarUrl() != null && !p.getAvatarUrl().isBlank();
        int level = CityAchievementLevels.levelOf(cityCount);
        return new AdminUserItem(
                p.getId().toString(),
                p.getPhoneE164(),
                p.getDisplayName(),
                hasAvatar ? "/v1/admin/users/" + p.getId() + "/avatar" : null,
                p.getEmail(),
                p.getRole(),
                p.isDisabled(),
                p.isRegistrationCompleted(),
                p.isGuest(),
                p.getCreatedAt(),
                p.getPendingDeletionAt(),
                cityCount,
                level,
                CityAchievementLevels.titleOf(cityCount),
                subscriptionTier == null || subscriptionTier.isBlank() ? "free" : subscriptionTier);
    }

    private AdminOrderItem toOrderItem(SubscriptionPayment p) {
        Profile u = p.getUser();
        return new AdminOrderItem(
                p.getId().toString(),
                u.getId().toString(),
                u.getDisplayName(),
                u.getPhoneE164(),
                p.getTier(),
                p.getBillingCycle(),
                p.getAmountCents(),
                p.getCurrency(),
                p.getPaymentChannel(),
                p.getStatus(),
                p.getPaidAt(),
                p.getCreatedAt());
    }

    private HelpArticleItem toHelpItem(HelpArticle a) {
        return new HelpArticleItem(
                a.getId().toString(),
                a.getSection(),
                a.getQuestion(),
                a.getAnswer(),
                a.getSortOrder(),
                a.isPublished(),
                a.getCreatedAt(),
                a.getUpdatedAt());
    }

    private AdminFeedbackItem toFeedbackItem(UserFeedback f) {
        Profile u = f.getUser();
        return new AdminFeedbackItem(
                f.getId().toString(),
                u.getId().toString(),
                u.getDisplayName(),
                u.getPhoneE164(),
                f.getContent(),
                f.getStatus(),
                f.getReply(),
                f.getRepliedAt(),
                f.getCreatedAt());
    }

    private AdminPlanItem toPlanItem(SubscriptionPlanEntity p) {
        return new AdminPlanItem(
                p.getTier(),
                p.getName(),
                p.getTagline(),
                p.getYearlyPriceCents(),
                p.getMonthlyPriceCents(),
                p.getOriginalYearlyPriceCents(),
                p.getMaxAlbums(),
                p.getMaxPhotosPerLocation(),
                p.isCloudBackup(),
                p.getPosterTemplates(),
                p.isAiTravelSummary(),
                p.getCollaborationMapMembers(),
                p.isSupportsTrial(),
                p.getTrialDays(),
                p.isActive());
    }

    private AdminPhotoItem toPhotoItem(LocationPhoto p) {
        return new AdminPhotoItem(
                p.getId().toString(),
                p.getUser().getId().toString(),
                p.getUser().getDisplayName(),
                p.getLocation().getId().toString(),
                p.getLocation().getName(),
                p.getModerationStatus(),
                p.getModerationReason(),
                p.getModerationRiskLevel(),
                p.getMimeType(),
                p.getWidth(),
                p.getHeight(),
                "/v1/admin/photos/" + p.getId() + "/file",
                p.getCreatedAt());
    }

    private AdminTravelItem toTravelItem(Location l) {
        Profile u = l.getUser();
        return new AdminTravelItem(
                l.getId().toString(),
                u.getId().toString(),
                u.getDisplayName(),
                u.getPhoneE164(),
                l.getName(),
                l.getStatus(),
                l.getVisitStartDate(),
                l.getVisitEndDate(),
                l.getThought(),
                l.getModerationStatus(),
                l.getCreatedAt());
    }

    private <T, R> PageResponse<R> pageOf(Page<T> page, java.util.function.Function<T, R> mapper) {
        return new PageResponse<>(
                page.getContent().stream().map(mapper).toList(),
                page.getNumber(),
                page.getSize(),
                page.getTotalElements(),
                page.getTotalPages());
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }

    private static int clampSize(int size) {
        if (size <= 0) {
            return 20;
        }
        return Math.min(size, 100);
    }
}
