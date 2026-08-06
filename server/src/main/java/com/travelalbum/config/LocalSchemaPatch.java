package com.travelalbum.config;

import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;
import org.springframework.core.annotation.Order;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * H2 文件库上 ddl-auto=update 偶尔不会给已有表加列，启动时显式补齐。
 */
@Configuration
@Profile("local")
public class LocalSchemaPatch {

    @Bean
    @Order(1)
    CommandLineRunner patchAdminColumns(JdbcTemplate jdbc) {
        return args -> {
            addColumnIfMissing(jdbc, "profiles", "role", "VARCHAR(20) DEFAULT 'USER'");
            addColumnIfMissing(jdbc, "profiles", "disabled", "BOOLEAN DEFAULT FALSE");
            jdbc.execute("UPDATE profiles SET role = 'USER' WHERE role IS NULL");
            jdbc.execute("UPDATE profiles SET disabled = FALSE WHERE disabled IS NULL");
        };
    }

    private static void addColumnIfMissing(
            JdbcTemplate jdbc, String table, String column, String definition) {
        Integer count = jdbc.queryForObject(
                """
                SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
                WHERE UPPER(TABLE_NAME) = UPPER(?) AND UPPER(COLUMN_NAME) = UPPER(?)
                """,
                Integer.class,
                table,
                column);
        if (count == null || count == 0) {
            jdbc.execute("ALTER TABLE " + table + " ADD COLUMN " + column + " " + definition);
        }
    }
}
