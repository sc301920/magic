package com.travelalbum.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "sms_send_logs")
public class SmsSendLog {

    @Id
    private UUID id = UUID.randomUUID();

    @Column(name = "phone_e164", nullable = false)
    private String phoneE164;

    @Column(name = "purpose")
    private String purpose;

    @Column(name = "success", nullable = false)
    private boolean success;

    @Column(name = "failure_reason")
    private String failureReason;

    @Column(name = "device_id")
    private String deviceId;

    @Column(name = "captcha_passed", nullable = false)
    private boolean captchaPassed;

    @Column(name = "otp_request_id")
    private UUID otpRequestId;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    public UUID getId() { return id; }
    public String getPhoneE164() { return phoneE164; }
    public void setPhoneE164(String phoneE164) { this.phoneE164 = phoneE164; }
    public String getPurpose() { return purpose; }
    public void setPurpose(String purpose) { this.purpose = purpose; }
    public boolean isSuccess() { return success; }
    public void setSuccess(boolean success) { this.success = success; }
    public String getFailureReason() { return failureReason; }
    public void setFailureReason(String failureReason) { this.failureReason = failureReason; }
    public String getDeviceId() { return deviceId; }
    public void setDeviceId(String deviceId) { this.deviceId = deviceId; }
    public boolean isCaptchaPassed() { return captchaPassed; }
    public void setCaptchaPassed(boolean captchaPassed) { this.captchaPassed = captchaPassed; }
    public UUID getOtpRequestId() { return otpRequestId; }
    public void setOtpRequestId(UUID otpRequestId) { this.otpRequestId = otpRequestId; }
    public Instant getCreatedAt() { return createdAt; }
}
