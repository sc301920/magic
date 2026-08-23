package com.travelalbum.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

@Entity
@Table(name = "achievement_definitions")
public class AchievementDefinition {

    @Id
    private int level;

    @Column(name = "min_cities", nullable = false)
    private int minCities;

    @Column(nullable = false, length = 50)
    private String title;

    @Column(columnDefinition = "TEXT")
    private String description;

    @Column(name = "icon_key", length = 40)
    private String iconKey;

    @Column(nullable = false)
    private boolean milestone = false;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    public int getLevel() { return level; }
    public void setLevel(int level) { this.level = level; }
    public int getMinCities() { return minCities; }
    public void setMinCities(int minCities) { this.minCities = minCities; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }
    public String getIconKey() { return iconKey; }
    public void setIconKey(String iconKey) { this.iconKey = iconKey; }
    public boolean isMilestone() { return milestone; }
    public void setMilestone(boolean milestone) { this.milestone = milestone; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
}
