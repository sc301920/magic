package com.travelalbum.service.moderation;

public interface ContentModerationService {

    /**
     * 审核图片字节。接口失败/超时应返回 PENDING，而不是抛错中断入库。
     */
    ModerationResult moderateImage(byte[] bytes);

    /**
     * 审核已上传到私有 OSS 的对象（优先路径）。
     * 默认回退为不支持时由实现方自行处理。
     */
    default ModerationResult moderateImageOss(String bucket, String objectKey, String regionId) {
        return ModerationResult.pending("当前审核实现不支持 OSS 对象审核");
    }

    /**
     * 审核文本；可返回 filteredText 作为过滤后的内容。
     */
    ModerationResult moderateText(String text);
}
