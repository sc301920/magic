package com.travelalbum.domain.entity;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.OneToMany;
import jakarta.persistence.OrderBy;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Entity
@Table(name = "user_feedbacks")
public class UserFeedback {

    @Id
    private UUID id = UUID.randomUUID();

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user_id", nullable = false)
    private Profile user;

    /** 首条用户反馈摘要，便于列表展示 */
    @Column(name = "content", nullable = false, length = 1000)
    private String content;

    /** OPEN | REPLIED | CLOSED */
    @Column(name = "status", nullable = false, length = 16)
    private String status = "OPEN";

    /** 最近一条客服回复摘要 */
    @Column(name = "reply", length = 2000)
    private String reply;

    @Column(name = "replied_at")
    private Instant repliedAt;

    /** 用户最近一次阅读该反馈会话的时间；用于未读客服回复提醒。 */
    @Column(name = "user_read_at")
    private Instant userReadAt;

    @OneToMany(mappedBy = "feedback", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("createdAt ASC")
    private List<FeedbackMessage> messages = new ArrayList<>();

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    public UUID getId() { return id; }
    public Profile getUser() { return user; }
    public void setUser(Profile user) { this.user = user; }
    public String getContent() { return content; }
    public void setContent(String content) { this.content = content; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public String getReply() { return reply; }
    public void setReply(String reply) { this.reply = reply; }
    public Instant getRepliedAt() { return repliedAt; }
    public void setRepliedAt(Instant repliedAt) { this.repliedAt = repliedAt; }
    public Instant getUserReadAt() { return userReadAt; }
    public void setUserReadAt(Instant userReadAt) { this.userReadAt = userReadAt; }
    public List<FeedbackMessage> getMessages() { return messages; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }

    public void addMessage(FeedbackMessage message) {
        message.setFeedback(this);
        messages.add(message);
    }
}
