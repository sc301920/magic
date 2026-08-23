package com.travelalbum.service;

import com.travelalbum.api.dto.FeedbackDtos.AppendFeedbackRequest;
import com.travelalbum.api.dto.FeedbackDtos.CreateFeedbackRequest;
import com.travelalbum.api.dto.FeedbackDtos.FeedbackMessageResponse;
import com.travelalbum.api.dto.FeedbackDtos.FeedbackResponse;
import com.travelalbum.api.dto.FeedbackDtos.ReplyFeedbackRequest;
import com.travelalbum.api.exception.ApiException;
import com.travelalbum.domain.entity.FeedbackMessage;
import com.travelalbum.domain.entity.Profile;
import com.travelalbum.domain.entity.UserFeedback;
import com.travelalbum.domain.repository.FeedbackMessageRepository;
import com.travelalbum.domain.repository.ProfileRepository;
import com.travelalbum.domain.repository.UserFeedbackRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Service
public class FeedbackService {

    private final UserFeedbackRepository feedbackRepository;
    private final FeedbackMessageRepository messageRepository;
    private final ProfileRepository profileRepository;
    private final boolean autoReplyEnabled;
    private final String autoReplyText;

    public FeedbackService(
            UserFeedbackRepository feedbackRepository,
            FeedbackMessageRepository messageRepository,
            ProfileRepository profileRepository,
            @Value("${app.feedback.auto-reply-enabled:false}") boolean autoReplyEnabled,
            @Value("${app.feedback.auto-reply-text:您好，感谢您的反馈！我们已收到并会尽快处理。}")
                    String autoReplyText) {
        this.feedbackRepository = feedbackRepository;
        this.messageRepository = messageRepository;
        this.profileRepository = profileRepository;
        this.autoReplyEnabled = autoReplyEnabled;
        this.autoReplyText = autoReplyText;
    }

    @Transactional(readOnly = true)
    public List<FeedbackResponse> listMine(UUID userId) {
        return feedbackRepository.findByUser_IdOrderByCreatedAtDesc(userId).stream()
                .map(this::toResponse)
                .toList();
    }

    @Transactional(readOnly = true)
    public FeedbackResponse getMine(UUID userId, UUID feedbackId) {
        return toResponse(requireMine(userId, feedbackId));
    }

    @Transactional(readOnly = true)
    public long unreadStaffReplyCount(UUID userId) {
        return feedbackRepository.countUnreadStaffReplies(userId);
    }

    /** 用户打开反馈详情时标记已读。 */
    @Transactional
    public FeedbackResponse markRead(UUID userId, UUID feedbackId) {
        UserFeedback feedback = requireMine(userId, feedbackId);
        feedback.setUserReadAt(Instant.now());
        return toResponse(feedback);
    }

    /** 批量标已读（管理/显式调用）；客户端进入列表不会自动调用。 */
    @Transactional
    public long markAllStaffRepliesRead(UUID userId) {
        List<UserFeedback> list = feedbackRepository.findByUser_IdOrderByCreatedAtDesc(userId);
        Instant now = Instant.now();
        long marked = 0;
        for (UserFeedback f : list) {
            if (hasUnreadStaffReply(f)) {
                f.setUserReadAt(now);
                marked++;
            }
        }
        if (marked > 0) {
            feedbackRepository.saveAll(list);
        }
        return marked;
    }

    @Transactional
    public FeedbackResponse create(UUID userId, CreateFeedbackRequest req) {
        Profile user = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        String content = req.content().trim();
        if (content.isEmpty()) {
            throw new ApiException("validation_error", "请填写反馈内容", HttpStatus.BAD_REQUEST);
        }

        UserFeedback feedback = new UserFeedback();
        feedback.setUser(user);
        feedback.setContent(content);
        feedback.setStatus("OPEN");
        addMessage(feedback, "USER", content);

        if (autoReplyEnabled && autoReplyText != null && !autoReplyText.isBlank()) {
            // 自动确认仅回执，不视为客服已处理，保持 OPEN 供管理端待办
            addAutoAck(feedback, autoReplyText.trim());
        }

        feedbackRepository.save(feedback);
        return toResponse(feedback);
    }

    /** 用户继续追问。 */
    @Transactional
    public FeedbackResponse appendMine(UUID userId, UUID feedbackId, AppendFeedbackRequest req) {
        UserFeedback feedback = requireMine(userId, feedbackId);
        if ("CLOSED".equalsIgnoreCase(feedback.getStatus())) {
            throw new ApiException("validation_error", "该反馈已关闭，无法继续回复", HttpStatus.BAD_REQUEST);
        }
        String content = req.content().trim();
        if (content.isEmpty()) {
            throw new ApiException("validation_error", "请填写反馈内容", HttpStatus.BAD_REQUEST);
        }
        migrateLegacyIfNeeded(feedback);
        addMessage(feedback, "USER", content);
        feedback.setStatus("OPEN");
        return toResponse(feedback);
    }

    /** 客服回复（管理员调用；旧用户自回接口保留兼容）。 */
    @Transactional
    public FeedbackResponse reply(UUID userId, UUID feedbackId, ReplyFeedbackRequest req) {
        UserFeedback feedback = requireMine(userId, feedbackId);
        migrateLegacyIfNeeded(feedback);
        return appendStaffReply(feedback, req.reply());
    }

    @Transactional
    public FeedbackResponse replyAsStaff(UUID feedbackId, ReplyFeedbackRequest req) {
        UserFeedback feedback = feedbackRepository.findById(feedbackId)
                .orElseThrow(() -> new ApiException("not_found", "反馈不存在", HttpStatus.NOT_FOUND));
        migrateLegacyIfNeeded(feedback);
        return appendStaffReply(feedback, req.reply());
    }

    private FeedbackResponse appendStaffReply(UserFeedback feedback, String rawReply) {
        String reply = rawReply == null ? "" : rawReply.trim();
        if (reply.isEmpty()) {
            throw new ApiException("validation_error", "请填写回复内容", HttpStatus.BAD_REQUEST);
        }
        addStaffReply(feedback, reply);
        return toResponse(feedback);
    }

    private void addStaffReply(UserFeedback feedback, String reply) {
        addMessage(feedback, "STAFF", reply);
        feedback.setReply(reply);
        feedback.setRepliedAt(Instant.now());
        feedback.setUserReadAt(null);
        feedback.setStatus("REPLIED");
    }

    /** 系统自动确认：写入客服消息，但不把工单标为已处理。 */
    private void addAutoAck(UserFeedback feedback, String reply) {
        addMessage(feedback, "STAFF", reply);
        feedback.setReply(reply);
        feedback.setRepliedAt(Instant.now());
        // 自动确认不算客服回复提醒，直接标为已读
        feedback.setUserReadAt(Instant.now());
        feedback.setStatus("OPEN");
    }

    private void addMessage(UserFeedback feedback, String sender, String content) {
        FeedbackMessage message = new FeedbackMessage();
        message.setSender(sender);
        message.setContent(content);
        feedback.addMessage(message);
    }

    private void migrateLegacyIfNeeded(UserFeedback f) {
        if (f.getMessages() != null && !f.getMessages().isEmpty()) {
            return;
        }
        if (messageRepository.countByFeedback_Id(f.getId()) > 0) {
            f.getMessages().addAll(messageRepository.findByFeedback_IdOrderByCreatedAtAsc(f.getId()));
            return;
        }
        if (f.getContent() != null && !f.getContent().isBlank()) {
            addMessage(f, "USER", f.getContent());
        }
        if (f.getReply() != null && !f.getReply().isBlank()) {
            FeedbackMessage staff = new FeedbackMessage();
            staff.setSender("STAFF");
            staff.setContent(f.getReply());
            f.addMessage(staff);
        }
    }

    private UserFeedback requireMine(UUID userId, UUID feedbackId) {
        return feedbackRepository.findByIdAndUser_Id(feedbackId, userId)
                .orElseThrow(() -> new ApiException("not_found", "反馈不存在", HttpStatus.NOT_FOUND));
    }

    /** 供管理端读取完整会话（含兼容旧数据合成）。 */
    @Transactional(readOnly = true)
    public List<FeedbackMessageResponse> listMessages(UUID feedbackId) {
        UserFeedback feedback = feedbackRepository.findById(feedbackId)
                .orElseThrow(() -> new ApiException("not_found", "反馈不存在", HttpStatus.NOT_FOUND));
        return ensureMessages(feedback).stream()
                .map(m -> new FeedbackMessageResponse(
                        m.getId() == null ? "" : m.getId().toString(),
                        m.getSender(),
                        m.getContent(),
                        m.getCreatedAt()))
                .toList();
    }

    private FeedbackResponse toResponse(UserFeedback f) {
        List<FeedbackMessageResponse> messages = ensureMessages(f).stream()
                .map(m -> new FeedbackMessageResponse(
                        m.getId() == null ? "" : m.getId().toString(),
                        m.getSender(),
                        m.getContent(),
                        m.getCreatedAt()))
                .toList();
        return new FeedbackResponse(
                f.getId().toString(),
                f.getContent(),
                f.getStatus(),
                f.getReply(),
                f.getRepliedAt(),
                f.getCreatedAt(),
                f.getUpdatedAt(),
                messages,
                hasUnreadStaffReply(f)
        );
    }

    private static boolean hasUnreadStaffReply(UserFeedback f) {
        if (f.getRepliedAt() == null) {
            return false;
        }
        if (!"REPLIED".equalsIgnoreCase(f.getStatus())) {
            return false;
        }
        Instant readAt = f.getUserReadAt();
        return readAt == null || readAt.isBefore(f.getRepliedAt());
    }

    /** 兼容旧数据：无消息表记录时，用 content/reply 合成会话。 */
    private List<FeedbackMessage> ensureMessages(UserFeedback f) {
        List<FeedbackMessage> existing = f.getMessages();
        if (existing != null && !existing.isEmpty()) {
            return existing;
        }
        if (messageRepository.countByFeedback_Id(f.getId()) > 0) {
            return messageRepository.findByFeedback_IdOrderByCreatedAtAsc(f.getId());
        }
        List<FeedbackMessage> synthesized = new ArrayList<>();
        if (f.getContent() != null && !f.getContent().isBlank()) {
            FeedbackMessage user = new FeedbackMessage();
            user.setSender("USER");
            user.setContent(f.getContent());
            user.setFeedback(f);
            synthesized.add(user);
        }
        if (f.getReply() != null && !f.getReply().isBlank()) {
            FeedbackMessage staff = new FeedbackMessage();
            staff.setSender("STAFF");
            staff.setContent(f.getReply());
            staff.setFeedback(f);
            synthesized.add(staff);
        }
        return synthesized;
    }
}
