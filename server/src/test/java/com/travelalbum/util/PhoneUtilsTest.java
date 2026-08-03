package com.travelalbum.util;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

class PhoneUtilsTest {

    @Test
    void toE164_cnMobile() {
        assertEquals("+8613800138000", PhoneUtils.toE164("13800138000", "+86"));
    }

    @Test
    void maskPhone() {
        assertEquals("138****8000", PhoneUtils.maskPhone("+8613800138000"));
    }

    @Test
    void isValidCnMobile() {
        assertTrue(PhoneUtils.isValidCnMobile("13800138000"));
        assertFalse(PhoneUtils.isValidCnMobile("12345"));
    }
}
