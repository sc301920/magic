package com.travelalbum.service;

import com.travelalbum.api.dto.LocationDtos.*;
import com.travelalbum.api.exception.ApiException;
import com.travelalbum.domain.entity.Location;
import com.travelalbum.domain.entity.LocationCompanion;
import com.travelalbum.domain.entity.LocationPhoto;
import com.travelalbum.domain.entity.Profile;
import com.travelalbum.domain.entity.SubscriptionPlanEntity;
import com.travelalbum.domain.entity.UserSubscriptionEntity;
import com.travelalbum.domain.repository.LocationCompanionRepository;
import com.travelalbum.domain.repository.LocationPhotoRepository;
import com.travelalbum.domain.repository.LocationRepository;
import com.travelalbum.domain.repository.ProfileRepository;
import com.travelalbum.domain.repository.SubscriptionPlanRepository;
import com.travelalbum.domain.repository.UserSubscriptionRepository;
import com.travelalbum.service.moderation.ContentModerationService;
import com.travelalbum.service.moderation.ModerationResult;
import com.travelalbum.service.moderation.ModerationStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
public class LocationService {

    private static final List<String> VALID_STATUS = List.of("visited", "wishlist");

    private final LocationRepository locationRepository;
    private final LocationCompanionRepository companionRepository;
    private final LocationPhotoRepository photoRepository;
    private final ProfileRepository profileRepository;
    private final PhotoStorageService photoStorageService;
    private final SubscriptionPlanRepository planRepository;
    private final UserSubscriptionRepository userSubscriptionRepository;
    private final ContentModerationService contentModerationService;

    public LocationService(
            LocationRepository locationRepository,
            LocationCompanionRepository companionRepository,
            LocationPhotoRepository photoRepository,
            ProfileRepository profileRepository,
            PhotoStorageService photoStorageService,
            SubscriptionPlanRepository planRepository,
            UserSubscriptionRepository userSubscriptionRepository,
            ContentModerationService contentModerationService) {
        this.locationRepository = locationRepository;
        this.companionRepository = companionRepository;
        this.photoRepository = photoRepository;
        this.profileRepository = profileRepository;
        this.photoStorageService = photoStorageService;
        this.planRepository = planRepository;
        this.userSubscriptionRepository = userSubscriptionRepository;
        this.contentModerationService = contentModerationService;
    }

    @Transactional
    public LocationPageResponse listLocationsPage(
            UUID userId,
            String status,
            int page,
            int size,
            Integer year,
            Integer month,
            String keyword) {
        if (status == null || status.isBlank()) {
            throw new ApiException("validation_error", "status 必填", HttpStatus.BAD_REQUEST);
        }
        validateStatus(status);
        cleanupDuplicateCities(userId, status);
        if (page < 0) {
            throw new ApiException("validation_error", "page 不能小于 0", HttpStatus.BAD_REQUEST);
        }
        int pageSize = Math.min(Math.max(size, 1), 50);
        LocalDate rangeStart = null;
        LocalDate rangeEnd = null;
        if (year != null && month != null) {
            if (month < 1 || month > 12) {
                throw new ApiException("validation_error", "month 须在 1-12", HttpStatus.BAD_REQUEST);
            }
            rangeStart = LocalDate.of(year, month, 1);
            rangeEnd = rangeStart.plusMonths(1);
        } else if (year != null) {
            rangeStart = LocalDate.of(year, 1, 1);
            rangeEnd = rangeStart.plusYears(1);
        }
        Page<Location> result = locationRepository.findPageByUserAndStatus(
                userId,
                status,
                rangeStart,
                rangeEnd,
                keyword != null ? keyword.trim() : null,
                PageRequest.of(page, pageSize));
        List<UUID> ids = result.getContent().stream().map(Location::getId).toList();
        Map<UUID, Integer> photoCounts = photoCountsByLocationIds(ids);
        Map<UUID, String> coverUrls = coverPhotoUrlsByLocationIds(ids);
        Map<UUID, List<String>> companions = companionsByLocationIds(ids);
        return new LocationPageResponse(
                result.getContent().stream()
                        .map(location -> toSummary(location, photoCounts, coverUrls, companions))
                        .toList(),
                page,
                pageSize,
                result.getTotalElements(),
                result.hasNext());
    }

    @Transactional
    public VisitedOverviewResponse getVisitedOverview(UUID userId, String status) {
        validateStatus(status);
        cleanupDuplicateCities(userId, status);
        List<Location> all = locationRepository.findAllByUserAndStatus(userId, status);
        Map<UUID, Integer> photoCounts = photoCountsByLocationIds(
                all.stream().map(Location::getId).toList());
        // cleanup 后同一城市仅一条
        int cityCount = all.size();
        int photoCount = 0;
        int totalVisitDays = 0;
        Map<Integer, int[]> yearStats = new LinkedHashMap<>();
        for (Location location : all) {
            int photos = photoCounts.getOrDefault(location.getId(), 0);
            photoCount += photos;
            Integer days = computeVisitDays(location.getVisitStartDate(), location.getVisitEndDate());
            totalVisitDays += days != null ? days : 0;
            int year = location.getVisitStartDate() != null
                    ? location.getVisitStartDate().getYear()
                    : LocalDate.now().getYear();
            int[] stats = yearStats.computeIfAbsent(year, ignored -> new int[] {0, 0});
            stats[0] += 1;
            stats[1] += photos;
        }
        List<VisitedYearBreakdown> byYear = new ArrayList<>();
        yearStats.entrySet().stream()
                .sorted(Map.Entry.<Integer, int[]>comparingByKey(Comparator.reverseOrder()))
                .forEach(entry -> byYear.add(new VisitedYearBreakdown(
                        entry.getKey(),
                        entry.getValue()[0],
                        entry.getValue()[1])));
        return new VisitedOverviewResponse(cityCount, photoCount, totalVisitDays, byYear);
    }

    @Transactional
    public List<LocationSummaryResponse> listLocations(UUID userId, String status) {
        if (status != null && !status.isBlank() && !VALID_STATUS.contains(status)) {
            throw new ApiException("validation_error", "status 须为 visited/wishlist", HttpStatus.BAD_REQUEST);
        }
        String filter = (status == null || status.isBlank()) ? null : status;
        if (filter != null) {
            cleanupDuplicateCities(userId, filter);
        }
        List<Location> locations = locationRepository.findByUserAndStatus(userId, filter);
        List<UUID> ids = locations.stream().map(Location::getId).toList();
        Map<UUID, Integer> photoCounts = photoCountsByLocationIds(ids);
        Map<UUID, String> coverUrls = coverPhotoUrlsByLocationIds(ids);
        Map<UUID, List<String>> companions = companionsByLocationIds(ids);
        return locations.stream()
                .map(location -> toSummary(location, photoCounts, coverUrls, companions))
                .toList();
    }

    @Transactional(readOnly = true)
    public LocationDetailResponse getLocation(UUID userId, UUID locationId) {
        Location location = requireLocation(userId, locationId);
        return toDetail(location);
    }

    @Transactional
    public LocationDetailResponse createLocation(UUID userId, CreateLocationRequest req) {
        validateStatus(req.status());
        Profile user = requireUser(userId);

        Location existing = findSameCity(userId, req.status(), req.name(), req.adcodePrefix());
        if (existing != null) {
            softDeleteOtherDuplicates(userId, req.status(), existing);
            mergeCreateIntoExisting(existing, req);
            validateDateRange(existing.getVisitStartDate(), existing.getVisitEndDate());
            moderateLocationText(existing, req.thought(), req.companions());
            if (req.companions() != null) {
                replaceCompanions(existing, req.companions());
            }
            return toDetail(existing);
        }

        Location location = new Location();
        location.setUser(user);
        location.setName(req.name().trim());
        location.setLatitude(req.latitude());
        location.setLongitude(req.longitude());
        location.setStatus(req.status());
        location.setAdcodePrefix(req.adcodePrefix());
        location.setVisitStartDate(req.visitStartDate());
        location.setVisitEndDate(req.visitEndDate());
        location.setNotes(req.notes());
        location.setThought(req.thought());
        location.setSortOrder(req.sortOrder() != null ? req.sortOrder() : 0);
        validateDateRange(location.getVisitStartDate(), location.getVisitEndDate());
        moderateLocationText(location, req.thought(), req.companions());

        locationRepository.save(location);
        replaceCompanions(location, req.companions());
        return toDetail(location);
    }

    @Transactional
    public LocationDetailResponse updateLocation(UUID userId, UUID locationId, UpdateLocationRequest req) {
        Location location = requireLocation(userId, locationId);

        if (req.name() != null) {
            location.setName(req.name().trim());
        }
        if (req.latitude() != null) {
            location.setLatitude(req.latitude());
        }
        if (req.longitude() != null) {
            location.setLongitude(req.longitude());
        }
        if (req.status() != null) {
            validateStatus(req.status());
            location.setStatus(req.status());
        }
        if (req.adcodePrefix() != null) {
            location.setAdcodePrefix(req.adcodePrefix());
        }
        if (req.visitStartDate() != null) {
            location.setVisitStartDate(req.visitStartDate());
        }
        if (req.visitEndDate() != null) {
            location.setVisitEndDate(req.visitEndDate());
        }
        if (req.notes() != null) {
            location.setNotes(req.notes());
        }
        if (req.thought() != null) {
            location.setThought(req.thought());
        }
        if (req.sortOrder() != null) {
            location.setSortOrder(req.sortOrder());
        }
        validateDateRange(location.getVisitStartDate(), location.getVisitEndDate());

        String thoughtForModeration = req.thought() != null ? req.thought() : location.getThought();
        List<String> companionsForModeration = req.companions() != null
                ? req.companions()
                : companionRepository.findByLocation_IdOrderBySortOrderAsc(location.getId())
                        .stream()
                        .map(LocationCompanion::getName)
                        .toList();
        if (req.thought() != null || req.companions() != null) {
            moderateLocationText(location, thoughtForModeration, companionsForModeration);
        }

        if (req.companions() != null) {
            replaceCompanions(location, req.companions());
        }

        return toDetail(location);
    }

    @Transactional
    public void deleteLocation(UUID userId, UUID locationId) {
        Location location = requireLocation(userId, locationId);
        location.setDeletedAt(Instant.now());
        photoRepository.findActiveByLocationId(locationId)
                .forEach(p -> p.setDeletedAt(Instant.now()));
    }

    @Transactional(readOnly = true)
    public List<LocationPhotoResponse> listPhotos(UUID userId, UUID locationId) {
        requireLocation(userId, locationId);
        return photoRepository.findActiveByLocationId(locationId).stream()
                .map(this::toPhotoResponse)
                .toList();
    }

    @Transactional
    public LocationPhotoResponse uploadPhoto(
            UUID userId,
            UUID locationId,
            MultipartFile file,
            Boolean isCover,
            Integer sortOrder) {
        Location location = requireLocation(userId, locationId);
        Profile user = location.getUser();
        assertPhotoQuota(userId, locationId);

        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (IOException e) {
            throw new ApiException("validation_error", "无法读取图片", HttpStatus.BAD_REQUEST);
        }

        // 1) 先入私有存储（本地或 OSS）
        PhotoStorageService.StoredFile stored =
                photoStorageService.store(userId, locationId, file);

        // 2) 阿里云图片审核增强版（OSS 对象优先；失败/超时 → PENDING）
        ModerationResult moderation = moderateStoredImage(stored, bytes);

        if (Boolean.TRUE.equals(isCover)) {
            photoRepository.findActiveByLocationId(locationId)
                    .forEach(p -> p.setCover(false));
        }

        LocationPhoto photo = new LocationPhoto();
        photo.setLocation(location);
        photo.setUser(user);
        photo.setStorageBucket(stored.storageBucket());
        photo.setStoragePath(stored.storagePath());
        photo.setMimeType(stored.mimeType());
        photo.setFileSizeBytes(stored.fileSizeBytes());
        photo.setSortOrder(sortOrder != null ? sortOrder : (int) photoRepository.countByLocation_IdAndDeletedAtIsNull(locationId));
        photo.setCover(Boolean.TRUE.equals(isCover));
        photo.setModerationStatus(moderation.status().name());
        photo.setModerationReason(moderation.reason());
        photo.setModerationRiskLevel(moderation.riskLevel());

        photoRepository.save(photo);
        return toPhotoResponse(photo);
    }

    /**
     * high 拒绝后，用户可申请人工复审：BLOCK → PENDING。
     */
    @Transactional
    public LocationPhotoResponse requestPhotoManualReview(UUID userId, UUID photoId) {
        LocationPhoto photo = photoRepository.findByIdAndUser_IdAndDeletedAtIsNull(photoId, userId)
                .orElseThrow(() -> new ApiException("not_found", "照片不存在", HttpStatus.NOT_FOUND));
        if (!"BLOCK".equals(photo.getModerationStatus())) {
            throw new ApiException(
                    "validation_error",
                    "仅被拒绝的照片可提交人工复审",
                    HttpStatus.BAD_REQUEST);
        }
        photo.setModerationStatus("PENDING");
        photo.setModerationReason("用户申请人工复审");
        return toPhotoResponse(photo);
    }

    private ModerationResult moderateStoredImage(
            PhotoStorageService.StoredFile stored,
            byte[] bytes) {
        try {
            if (stored.oss()) {
                String regionId = resolveOssRegionId();
                return contentModerationService.moderateImageOss(
                        stored.storageBucket(),
                        stored.storagePath(),
                        regionId);
            }
            return contentModerationService.moderateImage(bytes);
        } catch (Exception e) {
            return ModerationResult.pending("审核服务暂时不可用，保持审核中");
        }
    }

    private String resolveOssRegionId() {
        if (photoStorageService instanceof OssPhotoStorageService oss) {
            String endpoint = oss.endpoint();
            // https://oss-cn-shanghai.aliyuncs.com → cn-shanghai
            int idx = endpoint.indexOf("oss-");
            if (idx >= 0) {
                String rest = endpoint.substring(idx + 4);
                int dot = rest.indexOf('.');
                if (dot > 0) {
                    return rest.substring(0, dot);
                }
            }
        }
        return null;
    }

    @Transactional
    public void deletePhoto(UUID userId, UUID photoId) {
        LocationPhoto photo = photoRepository.findByIdAndUser_IdAndDeletedAtIsNull(photoId, userId)
                .orElseThrow(() -> new ApiException("not_found", "照片不存在", HttpStatus.NOT_FOUND));
        photo.setDeletedAt(Instant.now());
    }

    private void replaceCompanions(Location location, List<String> names) {
        companionRepository.deleteByLocationId(location.getId());
        if (names == null || names.isEmpty()) {
            return;
        }
        int order = 0;
        for (String raw : names) {
            if (raw == null || raw.isBlank()) {
                continue;
            }
            String name = raw.trim();
            if (name.length() > 50) {
                throw new ApiException("validation_error", "同行人姓名最多 50 字", HttpStatus.BAD_REQUEST);
            }
            ModerationResult nameResult = contentModerationService.moderateText(name);
            if (nameResult.status() == ModerationStatus.BLOCK) {
                throw new ApiException(
                        "content_blocked",
                        "同行人昵称包含不适宜信息，请修改后重试",
                        HttpStatus.UNPROCESSABLE_ENTITY);
            }
            if (nameResult.filteredText() != null) {
                name = nameResult.filteredText().trim();
            }
            if (name.isEmpty()) {
                continue;
            }
            LocationCompanion companion = new LocationCompanion();
            companion.setLocation(location);
            companion.setName(name);
            companion.setSortOrder(order++);
            companionRepository.save(companion);
        }
    }

    /**
     * 同一用户、同一状态、同一城市只保留一条：
     * 优先保留有照片 / 有随感 / 创建更早的记录，其余软删除。
     */
    private void cleanupDuplicateCities(UUID userId, String status) {
        List<Location> all = new ArrayList<>(locationRepository.findAllByUserAndStatus(userId, status));
        if (all.size() <= 1) {
            return;
        }
        Map<UUID, Integer> photoCounts = photoCountsByLocationIds(
                all.stream().map(Location::getId).toList());
        java.util.Set<UUID> removed = new java.util.HashSet<>();
        Instant now = Instant.now();
        for (int i = 0; i < all.size(); i++) {
            Location anchor = all.get(i);
            if (removed.contains(anchor.getId())) {
                continue;
            }
            List<Location> group = new ArrayList<>();
            group.add(anchor);
            for (int j = i + 1; j < all.size(); j++) {
                Location other = all.get(j);
                if (removed.contains(other.getId())) {
                    continue;
                }
                if (isSameCity(anchor, other.getName(), other.getAdcodePrefix())) {
                    group.add(other);
                }
            }
            if (group.size() <= 1) {
                continue;
            }
            Location keeper = pickKeeper(group, photoCounts);
            for (Location location : group) {
                if (location.getId().equals(keeper.getId())) {
                    continue;
                }
                location.setDeletedAt(now);
                removed.add(location.getId());
                photoRepository.findActiveByLocationId(location.getId())
                        .forEach(p -> p.setDeletedAt(now));
            }
        }
    }

    private Location findSameCity(UUID userId, String status, String name, String adcodePrefix) {
        return locationRepository.findAllByUserAndStatus(userId, status).stream()
                .filter(location -> isSameCity(location, name, adcodePrefix))
                .findFirst()
                .orElse(null);
    }

    private void softDeleteOtherDuplicates(UUID userId, String status, Location keeper) {
        Instant now = Instant.now();
        for (Location location : locationRepository.findAllByUserAndStatus(userId, status)) {
            if (location.getId().equals(keeper.getId())) {
                continue;
            }
            if (!isSameCity(keeper, location.getName(), location.getAdcodePrefix())) {
                continue;
            }
            location.setDeletedAt(now);
            photoRepository.findActiveByLocationId(location.getId())
                    .forEach(p -> p.setDeletedAt(now));
        }
    }

    private void mergeCreateIntoExisting(Location existing, CreateLocationRequest req) {
        if (req.name() != null && !req.name().isBlank()) {
            existing.setName(req.name().trim());
        }
        existing.setLatitude(req.latitude());
        existing.setLongitude(req.longitude());
        if (req.adcodePrefix() != null && !req.adcodePrefix().isBlank()) {
            existing.setAdcodePrefix(req.adcodePrefix());
        }
        if (req.visitStartDate() != null) {
            existing.setVisitStartDate(req.visitStartDate());
        }
        if (req.visitEndDate() != null) {
            existing.setVisitEndDate(req.visitEndDate());
        }
        if (req.notes() != null) {
            existing.setNotes(req.notes());
        }
        if (req.thought() != null) {
            existing.setThought(req.thought());
        }
        if (req.sortOrder() != null) {
            existing.setSortOrder(req.sortOrder());
        }
    }

    private Location pickKeeper(List<Location> group, Map<UUID, Integer> photoCounts) {
        return group.stream()
                .sorted(Comparator
                        .comparingInt((Location l) -> photoCounts.getOrDefault(l.getId(), 0))
                        .reversed()
                        .thenComparing((Location l) ->
                                l.getThought() != null && !l.getThought().isBlank() ? 1 : 0,
                                Comparator.reverseOrder())
                        .thenComparing(Location::getCreatedAt, Comparator.nullsLast(Comparator.naturalOrder())))
                .findFirst()
                .orElse(group.get(0));
    }

    private boolean isSameCity(Location location, String name, String adcodePrefix) {
        String leftAdcode = cityAdcodeKey(location.getAdcodePrefix());
        String rightAdcode = cityAdcodeKey(adcodePrefix);
        if (leftAdcode != null && rightAdcode != null && leftAdcode.equals(rightAdcode)) {
            return true;
        }
        return normalizeCityName(location.getName()).equals(normalizeCityName(name));
    }

    private static String cityAdcodeKey(String adcodePrefix) {
        if (adcodePrefix == null || adcodePrefix.isBlank()) {
            return null;
        }
        String prefix = adcodePrefix.trim();
        return prefix.length() >= 4 ? prefix.substring(0, 4) : prefix;
    }

    private static String normalizeCityName(String name) {
        if (name == null) {
            return "";
        }
        String n = name.trim();
        n = n.replaceAll("(特别行政区|自治区)$", "");
        n = n.replaceAll("(市|地区|盟)$", "");
        n = n.replaceAll("(自治县|林区|县|旗)$", "");
        return n;
    }

    private Location requireLocation(UUID userId, UUID locationId) {
        return locationRepository.findByIdAndUser_IdAndDeletedAtIsNull(locationId, userId)
                .orElseThrow(() -> new ApiException("not_found", "地点不存在", HttpStatus.NOT_FOUND));
    }

    private Profile requireUser(UUID userId) {
        return profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
    }

    private static void validateStatus(String status) {
        if (!VALID_STATUS.contains(status)) {
            throw new ApiException("validation_error", "status 须为 visited/wishlist", HttpStatus.BAD_REQUEST);
        }
    }

    private static void validateDateRange(LocalDate start, LocalDate end) {
        if (start != null && end != null && end.isBefore(start)) {
            throw new ApiException("validation_error", "结束日期不能早于开始日期", HttpStatus.BAD_REQUEST);
        }
    }

    private LocationSummaryResponse toSummary(Location location) {
        UUID id = location.getId();
        return toSummary(
                location,
                Map.of(id, (int) photoRepository.countByLocation_IdAndDeletedAtIsNull(id)),
                coverPhotoUrlsByLocationIds(List.of(id)),
                companionsByLocationIds(List.of(id)));
    }

    private LocationSummaryResponse toSummary(
            Location location,
            Map<UUID, Integer> photoCounts,
            Map<UUID, String> coverUrls,
            Map<UUID, List<String>> companions) {
        int photoCount = photoCounts.getOrDefault(location.getId(), 0);
        return new LocationSummaryResponse(
                location.getId().toString(),
                location.getName(),
                location.getLatitude(),
                location.getLongitude(),
                location.getStatus(),
                location.getAdcodePrefix(),
                computeVisitDays(location.getVisitStartDate(), location.getVisitEndDate()),
                photoCount,
                location.getSortOrder(),
                location.getVisitStartDate(),
                location.getVisitEndDate(),
                companions.getOrDefault(location.getId(), List.of()),
                coverUrls.get(location.getId())
        );
    }

    private Map<UUID, String> coverPhotoUrlsByLocationIds(Collection<UUID> locationIds) {
        Map<UUID, String> covers = new HashMap<>();
        if (locationIds == null || locationIds.isEmpty()) {
            return covers;
        }
        for (LocationPhoto photo : photoRepository.findActiveByLocationIds(locationIds)) {
            UUID locationId = photo.getLocation().getId();
            // 已按 cover DESC 排序，取每城第一张即可。
            covers.putIfAbsent(locationId, "/v1/files/photos/" + photo.getId());
        }
        return covers;
    }

    private Map<UUID, List<String>> companionsByLocationIds(Collection<UUID> locationIds) {
        Map<UUID, List<String>> result = new HashMap<>();
        if (locationIds == null || locationIds.isEmpty()) {
            return result;
        }
        for (LocationCompanion companion :
                companionRepository.findByLocation_IdInOrderBySortOrderAsc(locationIds)) {
            result.computeIfAbsent(companion.getLocation().getId(), key -> new ArrayList<>())
                    .add(companion.getName());
        }
        return result;
    }

    private Map<UUID, Integer> photoCountsByLocationIds(Collection<UUID> locationIds) {
        Map<UUID, Integer> counts = new HashMap<>();
        if (locationIds == null || locationIds.isEmpty()) {
            return counts;
        }
        for (Object[] row : photoRepository.countGroupedByLocationIds(locationIds)) {
            if (row == null || row.length < 2 || row[0] == null || row[1] == null) {
                continue;
            }
            counts.put((UUID) row[0], ((Number) row[1]).intValue());
        }
        return counts;
    }

    private LocationDetailResponse toDetail(Location location) {
        List<String> companions = companionRepository.findByLocation_IdOrderBySortOrderAsc(location.getId())
                .stream()
                .map(LocationCompanion::getName)
                .toList();
        List<LocationPhotoResponse> photos = photoRepository.findActiveByLocationId(location.getId()).stream()
                .map(this::toPhotoResponse)
                .toList();
        long photoCount = photos.size();

        return new LocationDetailResponse(
                location.getId().toString(),
                location.getName(),
                location.getLatitude(),
                location.getLongitude(),
                location.getStatus(),
                location.getAdcodePrefix(),
                location.getCountryCode(),
                location.getVisitStartDate(),
                location.getVisitEndDate(),
                location.getNotes(),
                location.getThought(),
                computeVisitDays(location.getVisitStartDate(), location.getVisitEndDate()),
                (int) photoCount,
                location.getSortOrder(),
                companions,
                photos,
                location.getCreatedAt(),
                location.getUpdatedAt()
        );
    }

    private LocationPhotoResponse toPhotoResponse(LocationPhoto photo) {
        return new LocationPhotoResponse(
                photo.getId().toString(),
                "/v1/files/photos/" + photo.getId(),
                photo.getMimeType(),
                photo.getFileSizeBytes(),
                photo.getWidth(),
                photo.getHeight(),
                photo.getSortOrder(),
                photo.isCover(),
                photo.getCreatedAt(),
                photo.getModerationStatus(),
                photo.getModerationReason(),
                photo.getModerationRiskLevel()
        );
    }

    private void assertPhotoQuota(UUID userId, UUID locationId) {
        long current = photoRepository.countByLocation_IdAndDeletedAtIsNull(locationId);
        String tier = userSubscriptionRepository.findByUser_Id(userId)
                .map(UserSubscriptionEntity::getTier)
                .orElse("free");
        SubscriptionPlanEntity plan = planRepository.findById(tier)
                .orElseGet(() -> planRepository.findById("free").orElse(null));
        if (plan == null || plan.getMaxPhotosPerLocation() == null) {
            return;
        }
        if (current >= plan.getMaxPhotosPerLocation()) {
            throw new ApiException(
                    "quota_exceeded",
                    "该地点照片已达套餐上限（" + plan.getMaxPhotosPerLocation() + " 张），升级套餐后可继续添加",
                    HttpStatus.CONFLICT);
        }
    }

    private void moderateLocationText(Location location, String thought, List<String> companions) {
        if (thought != null && !thought.isBlank()) {
            ModerationResult thoughtResult = contentModerationService.moderateText(thought.trim());
            if (thoughtResult.status() == ModerationStatus.BLOCK) {
                throw new ApiException(
                        "content_blocked",
                        thoughtResult.reason() != null
                                ? thoughtResult.reason()
                                : "内容包含不适宜信息，请修改后重试",
                        HttpStatus.UNPROCESSABLE_ENTITY);
            }
            String filteredThought = thoughtResult.filteredText() != null
                    ? thoughtResult.filteredText()
                    : thought.trim();
            location.setThought(filteredThought);
            location.setModerationStatus(thoughtResult.status().name());
            location.setModerationReason(thoughtResult.reason());
            return;
        }
        if (thought != null) {
            location.setThought(thought);
        }
        if ((thought == null || thought.isBlank())
                && (companions == null || companions.isEmpty())) {
            location.setModerationStatus("PASS");
            location.setModerationReason(null);
        }
    }

    private static Integer computeVisitDays(LocalDate start, LocalDate end) {
        if (start == null || end == null) {
            return null;
        }
        return (int) ChronoUnit.DAYS.between(start, end) + 1;
    }
}
