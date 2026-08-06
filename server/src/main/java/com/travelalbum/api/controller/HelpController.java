package com.travelalbum.api.controller;

import com.travelalbum.api.dto.HelpDtos.HelpFaqResponse;
import com.travelalbum.service.AdminService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/v1/help")
public class HelpController {

    private final AdminService adminService;

    public HelpController(AdminService adminService) {
        this.adminService = adminService;
    }

    @GetMapping("/faqs")
    public HelpFaqResponse faqs() {
        return adminService.publicFaqs();
    }
}
