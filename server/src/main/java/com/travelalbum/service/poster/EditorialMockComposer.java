package com.travelalbum.service.poster;

import javax.imageio.ImageIO;
import java.awt.BasicStroke;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.geom.RoundRectangle2D;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;

/**
 * 本地嵌入式合成：忠实保留原图 + 象牙色抽象记忆面板（无 GPT Image 时的联调实现）。
 * 正式环境由 Node worker（Sharp + GPT Image）替换。
 */
public final class EditorialMockComposer {

    private static final Color IVORY = new Color(0xF3, 0xF0, 0xE8);

    private EditorialMockComposer() {}

    public static Result compose(Path sourcePath, String preferredTitle) throws IOException {
        BufferedImage source = ImageIO.read(sourcePath.toFile());
        if (source == null) {
            throw new IOException("无法解码源图");
        }
        return compose(source, preferredTitle);
    }

    public static Result compose(InputStream in, String preferredTitle) throws IOException {
        BufferedImage source = ImageIO.read(in);
        if (source == null) {
            throw new IOException("无法解码源图");
        }
        return compose(source, preferredTitle);
    }

    public static Result compose(BufferedImage source, String preferredTitle) throws IOException {
        int srcW = source.getWidth();
        int srcH = source.getHeight();
        double aspect = srcW / (double) srcH;

        double photoRatio;
        if (aspect >= 1.15) {
            photoRatio = 0.45;
        } else if (aspect <= 0.85) {
            photoRatio = 0.62;
        } else {
            photoRatio = 0.53;
        }

        int canvasW = Math.min(1400, Math.max(900, srcW));
        int photoH = (int) Math.round(canvasW / aspect);
        // 以照片宽度铺满画布
        double scale = canvasW / (double) srcW;
        int scaledPhotoH = (int) Math.round(srcH * scale);
        int panelH = (int) Math.round(scaledPhotoH * ((1.0 - photoRatio) / photoRatio));
        panelH = Math.max(320, Math.min(720, panelH));
        int canvasH = scaledPhotoH + panelH;

        BufferedImage out = new BufferedImage(canvasW, canvasH, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = out.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
        g.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING, RenderingHints.VALUE_TEXT_ANTIALIAS_ON);

        g.drawImage(source, 0, 0, canvasW, scaledPhotoH, null);

        g.setColor(IVORY);
        g.fillRect(0, scaledPhotoH, canvasW, panelH);

        // 从照片采样 3 个主色（简化）
        Color c1 = sample(source, srcW / 4, srcH / 3);
        Color c2 = sample(source, srcW / 2, srcH / 2);
        Color c3 = sample(source, (srcW * 3) / 4, (srcH * 2) / 3);
        Color m1 = mute(c1);
        Color m2 = mute(c2);
        Color m3 = mute(c3);

        int motifW = (int) (canvasW * 0.36);
        int motifH = (int) (panelH * 0.42);
        int motifX = (canvasW - motifW) / 2;
        int motifY = scaledPhotoH + (int) (panelH * 0.22);

        // 稀疏抽象：色块 + 细轴 + 少量竖点
        g.setColor(m1);
        g.fill(new RoundRectangle2D.Float(motifX, motifY, motifW * 0.55f, motifH * 0.7f, 18, 18));
        g.setColor(m2);
        g.fill(new RoundRectangle2D.Float(
                motifX + motifW * 0.42f, motifY + motifH * 0.18f,
                motifW * 0.48f, motifH * 0.55f, 22, 22));
        g.setColor(m3);
        g.setStroke(new BasicStroke(2.2f));
        int axisY = motifY + (int) (motifH * 0.78);
        g.drawLine(motifX, axisY, motifX + motifW, axisY);

        g.setColor(new Color(m1.getRed(), m1.getGreen(), m1.getBlue(), 200));
        for (int i = 0; i < 5; i++) {
            int px = motifX + (int) (motifW * (0.12 + i * 0.16));
            int ph = 10 + (i % 3) * 6;
            int py = axisY - ph - 4;
            g.fillRoundRect(px, py, 5, ph, 4, 4);
        }

        g.dispose();

        ByteArrayOutputStream bos = new ByteArrayOutputStream();
        ImageIO.write(out, "jpg", bos);
        return new Result(bos.toByteArray(), null, null);
    }

    private static Color sample(BufferedImage img, int x, int y) {
        int px = Math.max(0, Math.min(img.getWidth() - 1, x));
        int py = Math.max(0, Math.min(img.getHeight() - 1, y));
        return new Color(img.getRGB(px, py));
    }

    private static Color mute(Color c) {
        float[] hsb = Color.RGBtoHSB(c.getRed(), c.getGreen(), c.getBlue(), null);
        hsb[1] = Math.min(0.35f, hsb[1] * 0.55f);
        hsb[2] = Math.min(0.78f, Math.max(0.45f, hsb[2] * 0.85f));
        return Color.getHSBColor(hsb[0], hsb[1], hsb[2]);
    }

    public static String titleFromCity(String cityName) {
        return null;
    }

    public record Result(byte[] jpegBytes, String titleEn, String subtitleEn) {}
}
