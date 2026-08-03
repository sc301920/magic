package com.travelalbum.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "subscription_plans")
public class SubscriptionPlanEntity {

    @Id
    private String tier;

    @Column(nullable = false)
    private String name;

    private String tagline;

    @Column(name = "yearly_price_cents", nullable = false)
    private int yearlyPriceCents;

    @Column(name = "monthly_price_cents", nullable = false)
    private int monthlyPriceCents;

    @Column(name = "original_yearly_price_cents")
    private Integer originalYearlyPriceCents;

    @Column(name = "max_albums")
    private Integer maxAlbums;

    @Column(name = "max_photos_per_location")
    private Integer maxPhotosPerLocation;

    @Column(name = "cloud_backup", nullable = false)
    private boolean cloudBackup;

    @Column(name = "poster_templates", nullable = false)
    private int posterTemplates;

    @Column(name = "ai_travel_summary", nullable = false)
    private boolean aiTravelSummary;

    @Column(name = "collaboration_map_members")
    private Integer collaborationMapMembers;

    @Column(name = "supports_trial", nullable = false)
    private boolean supportsTrial;

    @Column(name = "trial_days", nullable = false)
    private int trialDays;

    @Column(name = "is_active", nullable = false)
    private boolean isActive = true;

    public String getTier() { return tier; }
    public String getName() { return name; }
    public String getTagline() { return tagline; }
    public int getYearlyPriceCents() { return yearlyPriceCents; }
    public int getMonthlyPriceCents() { return monthlyPriceCents; }
    public Integer getOriginalYearlyPriceCents() { return originalYearlyPriceCents; }
    public Integer getMaxAlbums() { return maxAlbums; }
    public Integer getMaxPhotosPerLocation() { return maxPhotosPerLocation; }
    public boolean isCloudBackup() { return cloudBackup; }
    public int getPosterTemplates() { return posterTemplates; }
    public boolean isAiTravelSummary() { return aiTravelSummary; }
    public Integer getCollaborationMapMembers() { return collaborationMapMembers; }
    public boolean isSupportsTrial() { return supportsTrial; }
    public int getTrialDays() { return trialDays; }

    public static SubscriptionPlanEntity create(
            String tier,
            String name,
            String tagline,
            int yearlyPriceCents,
            int monthlyPriceCents,
            Integer originalYearlyPriceCents,
            Integer maxAlbums,
            Integer maxPhotosPerLocation,
            boolean cloudBackup,
            int posterTemplates,
            boolean aiTravelSummary,
            boolean supportsTrial,
            int trialDays,
            Integer collaborationMapMembers) {
        SubscriptionPlanEntity p = new SubscriptionPlanEntity();
        p.tier = tier;
        p.name = name;
        p.tagline = tagline;
        p.yearlyPriceCents = yearlyPriceCents;
        p.monthlyPriceCents = monthlyPriceCents;
        p.originalYearlyPriceCents = originalYearlyPriceCents;
        p.maxAlbums = maxAlbums;
        p.maxPhotosPerLocation = maxPhotosPerLocation;
        p.cloudBackup = cloudBackup;
        p.posterTemplates = posterTemplates;
        p.aiTravelSummary = aiTravelSummary;
        p.supportsTrial = supportsTrial;
        p.trialDays = trialDays;
        p.collaborationMapMembers = collaborationMapMembers;
        p.isActive = true;
        return p;
    }
}
