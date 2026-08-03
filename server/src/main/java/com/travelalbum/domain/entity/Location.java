package com.travelalbum.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "locations")
public class Location {

    @Id
    private UUID id = UUID.randomUUID();

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private Profile user;

    @Column(name = "album_id")
    private UUID albumId;

    @Column(nullable = false, length = 50)
    private String name;

    @Column(nullable = false)
    private double latitude;

    @Column(nullable = false)
    private double longitude;

    @Column(name = "adcode_prefix", length = 12)
    private String adcodePrefix;

    @Column(name = "country_code", nullable = false, length = 2)
    private String countryCode = "CN";

    @Column(name = "visit_start_date")
    private LocalDate visitStartDate;

    @Column(name = "visit_end_date")
    private LocalDate visitEndDate;

    @Column(length = 500)
    private String notes;

    @Column(columnDefinition = "TEXT")
    private String thought;

    @Column(nullable = false, length = 20)
    private String status = "visited";

    @Column(name = "sort_order", nullable = false)
    private int sortOrder = 0;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @Column(name = "deleted_at")
    private Instant deletedAt;

    @Column(name = "moderation_status", nullable = false, length = 16)
    private String moderationStatus = "PASS";

    @Column(name = "moderation_reason", length = 255)
    private String moderationReason;

    public UUID getId() { return id; }
    public Profile getUser() { return user; }
    public void setUser(Profile user) { this.user = user; }
    public UUID getAlbumId() { return albumId; }
    public void setAlbumId(UUID albumId) { this.albumId = albumId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public double getLatitude() { return latitude; }
    public void setLatitude(double latitude) { this.latitude = latitude; }
    public double getLongitude() { return longitude; }
    public void setLongitude(double longitude) { this.longitude = longitude; }
    public String getAdcodePrefix() { return adcodePrefix; }
    public void setAdcodePrefix(String adcodePrefix) { this.adcodePrefix = adcodePrefix; }
    public String getCountryCode() { return countryCode; }
    public void setCountryCode(String countryCode) { this.countryCode = countryCode; }
    public LocalDate getVisitStartDate() { return visitStartDate; }
    public void setVisitStartDate(LocalDate visitStartDate) { this.visitStartDate = visitStartDate; }
    public LocalDate getVisitEndDate() { return visitEndDate; }
    public void setVisitEndDate(LocalDate visitEndDate) { this.visitEndDate = visitEndDate; }
    public String getNotes() { return notes; }
    public void setNotes(String notes) { this.notes = notes; }
    public String getThought() { return thought; }
    public void setThought(String thought) { this.thought = thought; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public int getSortOrder() { return sortOrder; }
    public void setSortOrder(int sortOrder) { this.sortOrder = sortOrder; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
    public Instant getDeletedAt() { return deletedAt; }
    public void setDeletedAt(Instant deletedAt) { this.deletedAt = deletedAt; }
    public String getModerationStatus() { return moderationStatus; }
    public void setModerationStatus(String moderationStatus) { this.moderationStatus = moderationStatus; }
    public String getModerationReason() { return moderationReason; }
    public void setModerationReason(String moderationReason) { this.moderationReason = moderationReason; }
}
