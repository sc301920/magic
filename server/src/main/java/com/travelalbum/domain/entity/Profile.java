package com.travelalbum.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "profiles")
public class Profile {

    @Id
    private UUID id;

    @Column(name = "email", columnDefinition = "citext")
    private String email;

    @Column(name = "display_name")
    private String displayName;

    @Column(name = "avatar_url")
    private String avatarUrl;

    @Column(name = "locale", nullable = false)
    private String locale = "zh-CN";

    @Column(name = "is_guest", nullable = false)
    private boolean guest = false;

    @Column(name = "phone_e164")
    private String phoneE164;

    @Column(name = "phone_country_code", nullable = false)
    private String phoneCountryCode = "CN";

    @Column(name = "phone_verified_at")
    private Instant phoneVerifiedAt;

    @Column(name = "password_hash")
    private String passwordHash;

    @Column(name = "password_set_at")
    private Instant passwordSetAt;

    @Column(name = "registration_completed", nullable = false)
    private boolean registrationCompleted = false;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @Column(name = "pending_deletion_at")
    private Instant pendingDeletionAt;

    /** USER | ADMIN */
    @Column(name = "role", nullable = false, length = 20)
    private String role = "USER";

    /** 后台禁用账号后不可登录 App */
    @Column(name = "disabled", nullable = false)
    private boolean disabled = false;

    /** 管理后台角色编码，仅 ADMIN 账号使用 */
    @Column(name = "admin_role_code", length = 40)
    private String adminRoleCode;

    /** 最近登录客户端平台：APP | MINIPROGRAM | WEB | UNKNOWN */
    @Column(name = "client_platform", length = 20)
    private String clientPlatform;

    public Profile() {
        this.id = UUID.randomUUID();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public String getEmail() { return email; }
    public void setEmail(String email) { this.email = email; }
    public String getDisplayName() { return displayName; }
    public void setDisplayName(String displayName) { this.displayName = displayName; }
    public String getAvatarUrl() { return avatarUrl; }
    public void setAvatarUrl(String avatarUrl) { this.avatarUrl = avatarUrl; }
    public String getLocale() { return locale; }
    public void setLocale(String locale) { this.locale = locale; }
    public boolean isGuest() { return guest; }
    public void setGuest(boolean guest) { this.guest = guest; }
    public String getPhoneE164() { return phoneE164; }
    public void setPhoneE164(String phoneE164) { this.phoneE164 = phoneE164; }
    public String getPhoneCountryCode() { return phoneCountryCode; }
    public void setPhoneCountryCode(String phoneCountryCode) { this.phoneCountryCode = phoneCountryCode; }
    public Instant getPhoneVerifiedAt() { return phoneVerifiedAt; }
    public void setPhoneVerifiedAt(Instant phoneVerifiedAt) { this.phoneVerifiedAt = phoneVerifiedAt; }
    public String getPasswordHash() { return passwordHash; }
    public void setPasswordHash(String passwordHash) { this.passwordHash = passwordHash; }
    public Instant getPasswordSetAt() { return passwordSetAt; }
    public void setPasswordSetAt(Instant passwordSetAt) { this.passwordSetAt = passwordSetAt; }
    public boolean isRegistrationCompleted() { return registrationCompleted; }
    public void setRegistrationCompleted(boolean registrationCompleted) { this.registrationCompleted = registrationCompleted; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
    public Instant getPendingDeletionAt() { return pendingDeletionAt; }
    public void setPendingDeletionAt(Instant pendingDeletionAt) { this.pendingDeletionAt = pendingDeletionAt; }
    public String getRole() { return role; }
    public void setRole(String role) { this.role = role; }
    public boolean isDisabled() { return disabled; }
    public void setDisabled(boolean disabled) { this.disabled = disabled; }
    public String getAdminRoleCode() { return adminRoleCode; }
    public void setAdminRoleCode(String adminRoleCode) { this.adminRoleCode = adminRoleCode; }
    public String getClientPlatform() { return clientPlatform; }
    public void setClientPlatform(String clientPlatform) { this.clientPlatform = clientPlatform; }

    public boolean isAdmin() {
        return "ADMIN".equalsIgnoreCase(role);
    }

    public boolean hasPassword() {
        return passwordHash != null && !passwordHash.isBlank();
    }
}
