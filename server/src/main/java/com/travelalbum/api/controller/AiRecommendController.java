package com.travelalbum.api.controller;

import com.travelalbum.api.dto.AiRecommendDtos.CityRecommendRequest;
import com.travelalbum.api.dto.AiRecommendDtos.CityRecommendResponse;
import com.travelalbum.api.dto.AiVoiceTripDtos.VoiceTripParseRequest;
import com.travelalbum.api.dto.AiVoiceTripDtos.VoiceTripParseResponse;
import com.travelalbum.service.ai.AiCityRecommendService;
import com.travelalbum.service.ai.AiVoiceTripParseService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/v1/ai")
public class AiRecommendController {

    private final AiCityRecommendService aiCityRecommendService;
    private final AiVoiceTripParseService aiVoiceTripParseService;

    public AiRecommendController(
            AiCityRecommendService aiCityRecommendService,
            AiVoiceTripParseService aiVoiceTripParseService) {
        this.aiCityRecommendService = aiCityRecommendService;
        this.aiVoiceTripParseService = aiVoiceTripParseService;
    }

    @PostMapping("/city-recommend")
    public CityRecommendResponse cityRecommend(@Valid @RequestBody CityRecommendRequest body) {
        return aiCityRecommendService.recommend(body);
    }

    @PostMapping("/voice-trip-parse")
    public VoiceTripParseResponse voiceTripParse(@Valid @RequestBody VoiceTripParseRequest body) {
        return aiVoiceTripParseService.parse(body);
    }
}
