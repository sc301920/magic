package com.travelalbum.domain.repository;

import com.travelalbum.domain.entity.HelpArticle;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;
import java.util.UUID;

public interface HelpArticleRepository extends JpaRepository<HelpArticle, UUID> {

    @Query("""
            SELECT h FROM HelpArticle h
            WHERE h.published = true
            ORDER BY h.sortOrder ASC, h.createdAt ASC
            """)
    List<HelpArticle> findAllPublishedOrdered();

    List<HelpArticle> findAllByOrderBySortOrderAscCreatedAtAsc();
}
