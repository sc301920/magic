package com.travelalbum.admin;

import java.util.List;

public final class AdminRoutePermissions {

    private AdminRoutePermissions() {}

    public record RoutePermission(String key, String label) {}

    public static final List<RoutePermission> ALL = List.of(
            new RoutePermission("users", "用户管理"),
            new RoutePermission("orders", "订单管理"),
            new RoutePermission("wishlist", "心愿管理"),
            new RoutePermission("help", "帮助中心"),
            new RoutePermission("feedbacks", "用户反馈"),
            new RoutePermission("plans", "套餐管理"),
            new RoutePermission("photos", "照片审核"),
            new RoutePermission("travels", "旅行记录"),
            new RoutePermission("logs", "日志管理"),
            new RoutePermission("roles", "角色管理"),
            new RoutePermission("versions", "版本管理"),
            new RoutePermission("sms", "短信验证码"),
            new RoutePermission("postcards", "明信片额度"),
            new RoutePermission("achievements", "成就管理"),
            new RoutePermission("stats", "数据统计")
    );
}
