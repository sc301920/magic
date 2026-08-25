package com.travelalbum.service.sms;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "app.sms.provider", havingValue = "noop", matchIfMissing = true)
public class NoopSmsSender implements SmsSender {

    private static final Logger log = LoggerFactory.getLogger(NoopSmsSender.class);

    @Override
    public Mode mode() {
        return Mode.LOCAL_CODE;
    }

    @Override
    public String sendOtp(String phoneCn, String purpose, String localCode, int validSeconds) {
        log.info("[SMS noop] phone={} purpose={} code={} ttl={}s", phoneCn, purpose, localCode, validSeconds);
        return "noop";
    }
}
