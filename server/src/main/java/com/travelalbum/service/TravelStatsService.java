package com.travelalbum.service;

import com.travelalbum.api.dto.LocationDtos.TravelStatsResponse;
import com.travelalbum.domain.repository.LocationPhotoRepository;
import com.travelalbum.domain.repository.LocationRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Service
public class TravelStatsService {

    private final LocationRepository locationRepository;
    private final LocationPhotoRepository photoRepository;

    public TravelStatsService(
            LocationRepository locationRepository,
            LocationPhotoRepository photoRepository) {
        this.locationRepository = locationRepository;
        this.photoRepository = photoRepository;
    }

    @Transactional(readOnly = true)
    public TravelStatsResponse getMyStats(UUID userId) {
        int cityCount = (int) locationRepository.countByUser_IdAndDeletedAtIsNullAndStatus(userId, "visited");
        int wishlistCount = (int) locationRepository.countByUser_IdAndDeletedAtIsNullAndStatus(userId, "wishlist");
        int photoCount = (int) photoRepository.countByUser_IdAndDeletedAtIsNull(userId);
        int albumCount = cityCount == 0 ? 0 : Math.max(1, (cityCount + 3) / 4);

        return new TravelStatsResponse(albumCount, cityCount, photoCount, wishlistCount);
    }
}
