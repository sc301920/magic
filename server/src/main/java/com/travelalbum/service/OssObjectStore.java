package com.travelalbum.service;

import com.aliyun.oss.OSS;
import com.aliyun.oss.OSSClientBuilder;
import com.aliyun.oss.model.ListObjectsRequest;
import com.aliyun.oss.model.OSSObject;
import com.aliyun.oss.model.ObjectListing;
import com.aliyun.oss.model.ObjectMetadata;
import com.travelalbum.api.exception.ApiException;
import jakarta.annotation.PreDestroy;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.util.List;

/**
 * 共享 OSS 客户端。仅当 {@code app.upload.provider=oss} 时启用。
 */
@Component
@ConditionalOnProperty(name = "app.upload.provider", havingValue = "oss")
public class OssObjectStore {

    private final OSS ossClient;
    private final String bucket;
    private final String endpoint;

    public OssObjectStore(
            @Value("${app.upload.oss.endpoint}") String endpoint,
            @Value("${app.upload.oss.bucket}") String bucket,
            @Value("${app.upload.oss.access-key-id:}") String accessKeyId,
            @Value("${app.upload.oss.access-key-secret:}") String accessKeySecret) {
        String ak = blankToNull(accessKeyId);
        String sk = blankToNull(accessKeySecret);
        if (ak == null) {
            ak = blankToNull(System.getenv("ALIYUN_ACCESS_KEY_ID"));
        }
        if (sk == null) {
            sk = blankToNull(System.getenv("ALIYUN_ACCESS_KEY_SECRET"));
        }
        if (endpoint == null || endpoint.isBlank()
                || bucket == null || bucket.isBlank()
                || ak == null || sk == null) {
            throw new IllegalStateException(
                    "OSS upload enabled but endpoint/bucket/credentials are missing");
        }
        this.endpoint = endpoint.trim();
        this.bucket = bucket.trim();
        this.ossClient = new OSSClientBuilder().build(this.endpoint, ak, sk);
    }

    @PreDestroy
    void shutdown() {
        if (ossClient != null) {
            ossClient.shutdown();
        }
    }

    public String bucket() {
        return bucket;
    }

    public String endpoint() {
        return endpoint;
    }

    public void put(String objectKey, InputStream in, long contentLength, String contentType) {
        try {
            ObjectMetadata meta = new ObjectMetadata();
            if (contentType != null && !contentType.isBlank()) {
                meta.setContentType(contentType);
            }
            if (contentLength >= 0) {
                meta.setContentLength(contentLength);
            }
            ossClient.putObject(bucket, objectKey, in, meta);
        } catch (Exception e) {
            throw new ApiException("storage_error", "图片上传 OSS 失败", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    public void putBytes(String objectKey, byte[] bytes, String contentType) {
        put(objectKey, new ByteArrayInputStream(bytes), bytes.length, contentType);
    }

    public InputStream open(String objectKey) {
        try {
            OSSObject object = ossClient.getObject(bucket, objectKey);
            return object.getObjectContent();
        } catch (Exception e) {
            throw new ApiException("not_found", "文件不存在", HttpStatus.NOT_FOUND);
        }
    }

    public String contentType(String objectKey, String fallbackMime) {
        try {
            ObjectMetadata meta = ossClient.getObjectMetadata(bucket, objectKey);
            if (meta.getContentType() != null && !meta.getContentType().isBlank()) {
                return meta.getContentType();
            }
        } catch (Exception ignored) {
            // fall through
        }
        return fallbackMime != null ? fallbackMime : "application/octet-stream";
    }

    public long contentLength(String objectKey) {
        try {
            return ossClient.getObjectMetadata(bucket, objectKey).getContentLength();
        } catch (Exception e) {
            return -1;
        }
    }

    /** 删除指定前缀下对象（如某用户旧头像）。 */
    public void deleteByPrefix(String prefix) {
        String p = prefix == null ? "" : prefix;
        String marker = null;
        do {
            ListObjectsRequest req = new ListObjectsRequest(bucket).withPrefix(p).withMarker(marker);
            ObjectListing listing = ossClient.listObjects(req);
            List<String> keys = listing.getObjectSummaries().stream()
                    .map(s -> s.getKey())
                    .toList();
            for (String key : keys) {
                try {
                    ossClient.deleteObject(bucket, key);
                } catch (Exception ignored) {
                    // best-effort
                }
            }
            marker = listing.getNextMarker();
        } while (marker != null && !marker.isBlank());
    }

    private static String blankToNull(String s) {
        return s == null || s.isBlank() ? null : s;
    }
}
