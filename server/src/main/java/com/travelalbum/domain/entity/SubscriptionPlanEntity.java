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

    /** Free=1(终身) Pro=20/月 Max=100/月；应用层解释 period。 */
    @Column(name = "ai_postcard_monthly_limit", nullable = false)
    private int aiPostcardMonthlyLimit = 0;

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
    public void setName(String name) { this.name = name; }
    public String getTagline() { return tagline; }
    public void setTagline(String tagline) { this.tagline = tagline; }
    public int getYearlyPriceCents() { return yearlyPriceCents; }
    public void setYearlyPriceCents(int yearlyPriceCents) { this.yearlyPriceCents = yearlyPriceCents; }
    public int getMonthlyPriceCents() { return monthlyPriceCents; }
    public void setMonthlyPriceCents(int monthlyPriceCents) { this.monthlyPriceCents = monthlyPriceCents; }
    public Integer getOriginalYearlyPriceCents() { return originalYearlyPriceCents; }
    public void setOriginalYearlyPriceCents(Integer originalYearlyPriceCents) {
        this.originalYearlyPriceCents = originalYearlyPriceCents;
    }
    public Integer getMaxAlbums() { return maxAlbums; }
    public void setMaxAlbums(Integer maxAlbums) { this.maxAlbums = maxAlbums; }
    public Integer getMaxPhotosPerLocation() { return maxPhotosPerLocation; }
    public void setMaxPhotosPerLocation(Integer maxPhotosPerLocation) {
        this.maxPhotosPerLocation = maxPhotosPerLocation;
    }
    public boolean isCloudBackup() { return cloudBackup; }
    public void setCloudBackup(boolean cloudBackup) { this.cloudBackup = cloudBackup; }
    public int getPosterTemplates() { return posterTemplates; }
    public void setPosterTemplates(int posterTemplates) { this.posterTemplates = posterTemplates; }
    public int getAiPostcardMonthlyLimit() { return aiPostcardMonthlyLimit; }
    public void setAiPostcardMonthlyLimit(int aiPostcardMonthlyLimit) {
        this.aiPostcardMonthlyLimit = aiPostcardMonthlyLimit;
    }
    public boolean isAiTravelSummary() { return aiTravelSummary; }
    public void setAiTravelSummary(boolean aiTravelSummary) { this.aiTravelSummary = aiTravelSummary; }
    public Integer getCollaborationMapMembers() { return collaborationMapMembers; }
    public void setCollaborationMapMembers(Integer collaborationMapMembers) {
        this.collaborationMapMembers = collaborationMapMembers;
    }
    public boolean isSupportsTrial() { return supportsTrial; }
    public void setSupportsTrial(boolean supportsTrial) { this.supportsTrial = supportsTrial; }
    public int getTrialDays() { return trialDays; }
    public void setTrialDays(int trialDays) { this.trialDays = trialDays; }
    public boolean isActive() { return isActive; }
    public void setActive(boolean active) { this.isActive = active; }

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
        return create(
                tier, name, tagline,
                yearlyPriceCents, monthlyPriceCents, originalYearlyPriceCents,
                maxAlbums, maxPhotosPerLocation, cloudBackup, posterTemplates,
                defaultPostcardLimit(tier),
                aiTravelSummary, supportsTrial, trialDays, collaborationMapMembers);
    }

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
            int aiPostcardMonthlyLimit,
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
        p.aiPostcardMonthlyLimit = aiPostcardMonthlyLimit;
        p.aiTravelSummary = aiTravelSummary;
        p.supportsTrial = supportsTrial;
        p.trialDays = trialDays;
        p.collaborationMapMembers = collaborationMapMembers;
        p.isActive = true;
        return p;
    }

    private static int defaultPostcardLimit(String tier) {
        return switch (tier) {
            case "pro" -> 20;
            case "max", "explorer" -> 100;
            default -> 1;
        };
    }
}
