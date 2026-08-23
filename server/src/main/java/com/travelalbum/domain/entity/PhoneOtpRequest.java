package com.travelalbum.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "phone_otp_requests")
public class PhoneOtpRequest {

    @Id
    private UUID id = UUID.randomUUID();

    @Column(name = "phone_e164", nullable = false)
    private String phoneE164;

    @Column(name = "code_hash", nullable = false)
    private String codeHash;

    @Column(name = "purpose", nullable = false)
    private String purpose = "login";

    @Column(name = "attempts", nullable = false)
    private int attempts = 0;

    @Column(name = "max_attempts", nullable = false)
    private int maxAttempts = 5;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @Column(name = "consumed_at")
    private Instant consumedAt;

    @Column(name = "device_id")
    private String deviceId;

    @Column(name = "captcha_passed", nullable = false)
    private boolean captchaPassed = false;

    /** 仅本地/开发在开启 plaintext 日志时写入，生产环境为 null。 */
    @Column(name = "dev_code", length = 10)
    private String devCode;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    public UUID getId() { return id; }
    public String getPhoneE164() { return phoneE164; }
    public void setPhoneE164(String phoneE164) { this.phoneE164 = phoneE164; }
    public String getCodeHash() { return codeHash; }
    public void setCodeHash(String codeHash) { this.codeHash = codeHash; }
    public String getPurpose() { return purpose; }
    public void setPurpose(String purpose) { this.purpose = purpose; }
    public int getAttempts() { return attempts; }
    public void incrementAttempts() { this.attempts++; }
    public int getMaxAttempts() { return maxAttempts; }
    public Instant getExpiresAt() { return expiresAt; }
    public void setExpiresAt(Instant expiresAt) { this.expiresAt = expiresAt; }
    public Instant getConsumedAt() { return consumedAt; }
    public void setConsumedAt(Instant consumedAt) { this.consumedAt = consumedAt; }
    public String getDeviceId() { return deviceId; }
    public void setDeviceId(String deviceId) { this.deviceId = deviceId; }
    public boolean isCaptchaPassed() { return captchaPassed; }
    public void setCaptchaPassed(boolean captchaPassed) { this.captchaPassed = captchaPassed; }
    public String getDevCode() { return devCode; }
    public void setDevCode(String devCode) { this.devCode = devCode; }
    public Instant getCreatedAt() { return createdAt; }
}
