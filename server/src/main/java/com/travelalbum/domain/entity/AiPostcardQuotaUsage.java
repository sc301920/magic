package com.travelalbum.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;
import org.hibernate.annotations.UpdateTimestamp;

import java.io.Serializable;
import java.time.Instant;
import java.util.Objects;
import java.util.UUID;

@Entity
@Table(name = "ai_postcard_quota_usage")
@IdClass(AiPostcardQuotaUsage.Pk.class)
public class AiPostcardQuotaUsage {

    @Id
    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Id
    @Column(name = "period_key", nullable = false, length = 20)
    private String periodKey;

    @Column(name = "used_count", nullable = false)
    private int usedCount = 0;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    public UUID getUserId() { return userId; }
    public void setUserId(UUID userId) { this.userId = userId; }
    public String getPeriodKey() { return periodKey; }
    public void setPeriodKey(String periodKey) { this.periodKey = periodKey; }
    public int getUsedCount() { return usedCount; }
    public void setUsedCount(int usedCount) { this.usedCount = usedCount; }
    public Instant getUpdatedAt() { return updatedAt; }

    public static class Pk implements Serializable {
        private UUID userId;
        private String periodKey;

        public Pk() {}

        public Pk(UUID userId, String periodKey) {
            this.userId = userId;
            this.periodKey = periodKey;
        }

        @Override
        public boolean equals(Object o) {
            if (this == o) return true;
            if (!(o instanceof Pk pk)) return false;
            return Objects.equals(userId, pk.userId) && Objects.equals(periodKey, pk.periodKey);
        }

        @Override
        public int hashCode() {
            return Objects.hash(userId, periodKey);
        }
    }
}
