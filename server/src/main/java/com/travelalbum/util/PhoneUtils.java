package com.travelalbum.util;

import java.util.regex.Pattern;

public final class PhoneUtils {

    private static final Pattern CN_MOBILE = Pattern.compile("^1\\d{10}$");

    private PhoneUtils() {}

    public static boolean isValidCnMobile(String phone) {
        if (phone == null) {
            return false;
        }
        String digits = phone.replaceAll("\\D", "");
        return CN_MOBILE.matcher(digits).matches();
    }

    public static String toE164(String phone, String countryCode) {
        String digits = phone.replaceAll("\\D", "");
        String ccRaw = countryCode == null ? "" : countryCode.trim();
        String cc;
        if (ccRaw.isEmpty() || "CN".equalsIgnoreCase(ccRaw) || "+86".equals(ccRaw)) {
            cc = "86";
        } else {
            cc = ccRaw.replaceAll("\\D", "");
            if (cc.isEmpty()) {
                cc = "86";
            }
        }
        if (digits.startsWith(cc)) {
            return "+" + digits;
        }
        return "+" + cc + digits;
    }

    public static String maskPhone(String phoneE164) {
        if (phoneE164 == null || phoneE164.length() < 8) {
            return phoneE164;
        }
        String digits = phoneE164.replaceAll("\\D", "");
        if (digits.length() >= 11) {
            String local = digits.length() > 11 ? digits.substring(digits.length() - 11) : digits;
            return local.substring(0, 3) + "****" + local.substring(local.length() - 4);
        }
        return phoneE164;
    }
}
