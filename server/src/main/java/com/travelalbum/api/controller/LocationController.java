package com.travelalbum.api.controller;

import com.travelalbum.api.dto.LocationDtos.*;
import com.travelalbum.security.CurrentUser;
import com.travelalbum.service.LocationService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/v1/locations")
public class LocationController {

    private final LocationService locationService;

    public LocationController(LocationService locationService) {
        this.locationService = locationService;
    }

    @GetMapping("/overview")
    public VisitedOverviewResponse visitedOverview(
            @RequestParam(defaultValue = "visited") String status) {
        return locationService.getVisitedOverview(CurrentUser.requireUserId(), status);
    }

    @GetMapping("/page")
    public LocationPageResponse listLocationsPage(
            @RequestParam String status,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(required = false) Integer year,
            @RequestParam(required = false) Integer month,
            @RequestParam(required = false) String keyword) {
        return locationService.listLocationsPage(
                CurrentUser.requireUserId(), status, page, size, year, month, keyword);
    }

    @GetMapping
    public List<LocationSummaryResponse> listLocations(
            @RequestParam(required = false) String status) {
        return locationService.listLocations(CurrentUser.requireUserId(), status);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public LocationDetailResponse createLocation(@Valid @RequestBody CreateLocationRequest body) {
        return locationService.createLocation(CurrentUser.requireUserId(), body);
    }

    @GetMapping("/{id}")
    public LocationDetailResponse getLocation(@PathVariable UUID id) {
        return locationService.getLocation(CurrentUser.requireUserId(), id);
    }

    @PatchMapping("/{id}")
    public LocationDetailResponse updateLocation(
            @PathVariable UUID id,
            @Valid @RequestBody UpdateLocationRequest body) {
        return locationService.updateLocation(CurrentUser.requireUserId(), id, body);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteLocation(@PathVariable UUID id) {
        locationService.deleteLocation(CurrentUser.requireUserId(), id);
    }

    @GetMapping("/{id}/photos")
    public List<LocationPhotoResponse> listPhotos(@PathVariable UUID id) {
        return locationService.listPhotos(CurrentUser.requireUserId(), id);
    }

    @PostMapping(value = "/{id}/photos", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    public LocationPhotoResponse uploadPhoto(
            @PathVariable UUID id,
            @RequestPart("file") MultipartFile file,
            @RequestParam(required = false) Boolean isCover,
            @RequestParam(required = false) Integer sortOrder) {
        return locationService.uploadPhoto(CurrentUser.requireUserId(), id, file, isCover, sortOrder);
    }

    @DeleteMapping("/{locationId}/photos/{photoId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deletePhoto(
            @PathVariable UUID locationId,
            @PathVariable UUID photoId) {
        locationService.deletePhoto(CurrentUser.requireUserId(), photoId);
    }

    /** 高风险拒绝后申请人工复审。 */
    @PostMapping("/photos/{photoId}/appeal")
    public LocationPhotoResponse appealPhoto(@PathVariable UUID photoId) {
        return locationService.requestPhotoManualReview(CurrentUser.requireUserId(), photoId);
    }
}
