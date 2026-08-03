package com.travelalbum.service;

import com.travelalbum.api.dto.AuthDtos.UserProfileResponse;
import com.travelalbum.domain.entity.Profile;
import com.travelalbum.util.PhoneUtils;
import org.springframework.stereotype.Component;

@Component
public class ProfileMapper {

    public UserProfileResponse toResponse(Profile profile) {
        return new UserProfileResponse(
                profile.getId().toString(),
                profile.getPhoneE164() != null ? PhoneUtils.maskPhone(profile.getPhoneE164()) : null,
                profile.getDisplayName(),
                profile.getAvatarUrl(),
                profile.getPhoneVerifiedAt() != null,
                profile.hasPassword(),
                profile.isRegistrationCompleted(),
                profile.getCreatedAt()
        );
    }
}
