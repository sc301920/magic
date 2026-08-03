package com.travelalbum;

import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

@SpringBootApplication
@EnableScheduling
public class TravelAlbumApplication {

    public static void main(String[] args) {
        SpringApplication.run(TravelAlbumApplication.class, args);
    }
}
