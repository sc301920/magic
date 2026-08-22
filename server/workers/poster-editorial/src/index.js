import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import sharp from 'sharp';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '..');

async function loadDotEnv() {
  try {
    const raw = await fs.readFile(path.join(ROOT, '.env'), 'utf8');
    for (const line of raw.split(/\r?\n/)) {
      const t = line.trim();
      if (!t || t.startsWith('#')) continue;
      const i = t.indexOf('=');
      if (i <= 0) continue;
      const k = t.slice(0, i).trim();
      let v = t.slice(i + 1).trim();
      if ((v.startsWith('"') && v.endsWith('"')) || (v.startsWith("'") && v.endsWith("'"))) {
        v = v.slice(1, -1);
      }
      if (!(k in process.env) || !process.env[k]) {
        process.env[k] = v;
      }
    }
  } catch {
    // optional
  }
}

await loadDotEnv();

const { Agent, ProxyAgent, fetch: undiciFetch } = await import('undici');

const proxyUrl = process.env.HTTPS_PROXY || process.env.HTTP_PROXY || process.env.https_proxy || process.env.http_proxy;
const openaiDispatcher = proxyUrl ? new ProxyAgent(proxyUrl) : undefined;
const directDispatcher = new Agent();

if (proxyUrl) {
  console.log(`[env] openai_proxy=${proxyUrl} (Seedream/方舟走直连)`);
}

const API_BASE = (process.env.API_BASE || 'http://127.0.0.1:8080').replace(/\/$/, '');
const WORKER_KEY = process.env.WORKER_KEY || 'dev-poster-worker-key';
const OPENAI_API_KEY = process.env.OPENAI_API_KEY || '';
const OPENAI_BASE_URL = (process.env.OPENAI_BASE_URL || 'https://api.openai.com/v1').replace(/\/$/, '');
const VISION_MODEL = process.env.VISION_MODEL || 'gpt-4o-mini';
const IMAGE_PROVIDER = (process.env.IMAGE_PROVIDER || 'seedream').toLowerCase();
const IMAGE_MODEL = process.env.IMAGE_MODEL || 'gpt-image-1';
const ARK_API_KEY = process.env.ARK_API_KEY || process.env.VOLC_API_KEY || '';
const ARK_BASE_URL = (process.env.ARK_BASE_URL || 'https://ark.cn-beijing.volces.com/api/v3').replace(/\/$/, '');
const SEEDREAM_MODEL = process.env.SEEDREAM_MODEL || 'doubao-seedream-5-0-260128';
const MOCK = process.env.MOCK === '1';
const POLL_MS = Number(process.env.POLL_MS || 3000);
const LOCAL_UPLOAD_ROOT = process.env.LOCAL_UPLOAD_ROOT
  || path.resolve(ROOT, '../../data/uploads/photos');

const PROMPT_PATH = path.join(ROOT, 'prompts', 'photo-abstract-editorial-prompt.en.md');

console.log(`[env] mock=${MOCK} provider=${IMAGE_PROVIDER} seedream=${SEEDREAM_MODEL} vision=${VISION_MODEL} root=${LOCAL_UPLOAD_ROOT} arkKey=${ARK_API_KEY ? 'set' : 'MISSING'}`);

async function api(pathname, { method = 'GET', body } = {}) {
  const res = await fetch(`${API_BASE}${pathname}`, {
    method,
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/json',
      'X-Worker-Key': WORKER_KEY,
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = { raw: text };
  }
  if (!res.ok) {
    throw new Error(`API ${method} ${pathname} → ${res.status}: ${text}`);
  }
  return json;
}

async function progress(jobId, payload) {
  return api(`/v1/internal/poster/jobs/${jobId}/progress`, {
    method: 'POST',
    body: payload,
  });
}

async function loadSourceBuffer(objectKey) {
  const localPath = path.join(LOCAL_UPLOAD_ROOT, objectKey.replace(/^\/+/, ''));
  try {
    return await fs.readFile(localPath);
  } catch {
    // OSS 模式：可在此用 ali-oss get；当前优先本地路径
    throw new Error(`找不到源图: ${localPath}`);
  }
}

async function readSkillPrompt() {
  try {
    return await fs.readFile(PROMPT_PATH, 'utf8');
  } catch {
    return 'Create an abstract memory panel derived from the photo, ivory background #F3F0E8, sparse marks, poetic English title.';
  }
}

function seedreamPanelPrompt(skillPrompt) {
  return [
    'Using the uploaded photograph as the ONLY content source, generate ONLY the lower abstract memory panel for a photo-abstract-editorial postcard.',
    'Do NOT redraw, restyle, extend, or include the original photograph. Do NOT add frames, shadows, collage, tape, mockups, watermarks, dates, logos, or extra labels.',
    'Flat continuous ivory background #F3F0E8. Sparse photo-derived abstract marks (one primary mark family, at most two supporting). Muted palette extracted from the photo. Generous whitespace.',
    'Do not write any text, letters, numbers, or captions anywhere on the panel.',
    'Wide horizontal composition.',
    skillPrompt.slice(0, 8000),
  ].join('\n\n');
}

async function understandAndPrompt(sourceBytes, skillPrompt) {
  if (MOCK) {
    return {
      titleEn: null,
      subtitleEn: null,
      abstractPrompt: seedreamPanelPrompt(skillPrompt),
    };
  }

  if (IMAGE_PROVIDER === 'seedream' || !OPENAI_API_KEY) {
    return {
      titleEn: null,
      subtitleEn: null,
      abstractPrompt: seedreamPanelPrompt(skillPrompt),
    };
  }

  const b64 = sourceBytes.toString('base64');
  const res = await undiciFetch(`${OPENAI_BASE_URL}/chat/completions`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${OPENAI_API_KEY}`,
      'Content-Type': 'application/json',
    },
    dispatcher: openaiDispatcher,
    body: JSON.stringify({
      model: VISION_MODEL,
      temperature: 0.4,
      response_format: { type: 'json_object' },
      messages: [
        {
          role: 'system',
          content:
            'You analyze a travel photo for a photo-abstract-editorial postcard. Return JSON only: {titleEn, subtitleEn|null, abstractPrompt}. titleEn: 2-5 English words. abstractPrompt: English prompt for image model to generate ONLY the lower abstract ivory panel (no photo, no frame). Follow the skill rules.',
        },
        {
          role: 'user',
          content: [
            { type: 'text', text: skillPrompt.slice(0, 12000) },
            {
              type: 'image_url',
              image_url: { url: `data:image/jpeg;base64,${b64}` },
            },
          ],
        },
      ],
    }),
  });
  const json = await res.json();
  if (!res.ok) {
    throw new Error(`vision failed: ${JSON.stringify(json)}`);
  }
  const raw = json.choices?.[0]?.message?.content || '{}';
  const parsed = JSON.parse(raw);
  return {
    titleEn: parsed.titleEn || null,
    subtitleEn: parsed.subtitleEn || null,
    abstractPrompt: parsed.abstractPrompt || seedreamPanelPrompt(skillPrompt),
  };
}

async function decodeGeneratedImage(item) {
  if (item?.b64_json) {
    return Buffer.from(item.b64_json, 'base64');
  }
  if (item?.url) {
    const imgRes = await undiciFetch(item.url, { dispatcher: directDispatcher });
    if (!imgRes.ok) {
      throw new Error(`download generated image failed: ${imgRes.status}`);
    }
    return Buffer.from(await imgRes.arrayBuffer());
  }
  throw new Error(`image gen missing payload: ${JSON.stringify(item || {}).slice(0, 400)}`);
}

function friendlySeedreamError(json) {
  const err = json?.error || {};
  const code = String(err.code || err.type || '');
  const msg = String(err.message || JSON.stringify(json));
  if (code === 'ModelNotOpen' || msg.includes('has not activated')) {
    return '火山方舟尚未开通 Seedream 5.0 Lite，请在控制台开通该模型后再试';
  }
  if (code === 'InsufficientBalance' || msg.includes('balance')) {
    return '火山方舟余额不足，请充值后再试';
  }
  return `生图失败：${msg}`.slice(0, 400);
}

async function heartbeatProgress(jobId, from, to, intervalMs) {
  let p = from;
  return setInterval(() => {
    p = Math.min(to, p + 2);
    progress(jobId, { status: 'generating', progress: p }).catch(() => {});
  }, intervalMs);
}

async function generateWithSeedream(sourceBytes, abstractPrompt) {
  if (!ARK_API_KEY) {
    throw new Error('ARK_API_KEY 未配置：请把火山方舟 Key 填进 server/workers/poster-editorial/.env 后重启 Worker');
  }
  const mime = sourceBytes[0] === 0x89 ? 'image/png' : 'image/jpeg';
  const dataUrl = `data:${mime};base64,${sourceBytes.toString('base64')}`;
  const res = await undiciFetch(`${ARK_BASE_URL}/images/generations`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${ARK_API_KEY}`,
      'Content-Type': 'application/json',
    },
    dispatcher: directDispatcher,
    body: JSON.stringify({
      model: SEEDREAM_MODEL,
      prompt: abstractPrompt,
      image: dataUrl,
      size: '2K',
      watermark: false,
      output_format: 'png',
      response_format: 'b64_json',
    }),
  });
  const json = await res.json();
  if (!res.ok) {
    throw new Error(friendlySeedreamError(json));
  }
  return decodeGeneratedImage(json.data?.[0]);
}

async function generateWithOpenAI(abstractPrompt) {
  if (!OPENAI_API_KEY) {
    throw new Error('OPENAI_API_KEY 未配置');
  }
  const res = await undiciFetch(`${OPENAI_BASE_URL}/images/generations`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${OPENAI_API_KEY}`,
      'Content-Type': 'application/json',
    },
    dispatcher: openaiDispatcher,
    body: JSON.stringify({
      model: IMAGE_MODEL,
      prompt: abstractPrompt,
      size: '1024x1024',
      quality: 'high',
      output_format: 'png',
    }),
  });
  const json = await res.json();
  if (!res.ok) {
    throw new Error(`image gen failed: ${JSON.stringify(json)}`);
  }
  return decodeGeneratedImage(json.data?.[0]);
}

async function generateAbstractPanel(jobId, sourceBytes, abstractPrompt, width, height) {
  if (MOCK) {
    const svg = `
<svg width="${width}" height="${height}" xmlns="http://www.w3.org/2000/svg">
  <rect width="100%" height="100%" fill="#F3F0E8"/>
  <rect x="${Math.round(width * 0.32)}" y="${Math.round(height * 0.28)}" width="${Math.round(width * 0.22)}" height="${Math.round(height * 0.34)}" rx="16" fill="#C4B7A6"/>
  <rect x="${Math.round(width * 0.48)}" y="${Math.round(height * 0.34)}" width="${Math.round(width * 0.2)}" height="${Math.round(height * 0.28)}" rx="18" fill="#A89F90"/>
  <line x1="${Math.round(width * 0.3)}" y1="${Math.round(height * 0.68)}" x2="${Math.round(width * 0.7)}" y2="${Math.round(height * 0.68)}" stroke="#8A8074" stroke-width="3"/>
</svg>`;
    return sharp(Buffer.from(svg)).png().toBuffer();
  }
  if (IMAGE_PROVIDER === 'seedream') {
    const timer = await heartbeatProgress(jobId, 48, 72, 2500);
    try {
      return await generateWithSeedream(sourceBytes, abstractPrompt);
    } finally {
      clearInterval(timer);
    }
  }
  return generateWithOpenAI(abstractPrompt);
}

async function composePostcard(photoBytes, panelBytes) {
  const photo = sharp(photoBytes);
  const meta = await photo.metadata();
  const srcW = meta.width || 1200;
  const srcH = meta.height || 900;
  const aspect = srcW / srcH;

  let photoRatio = 0.53;
  if (aspect >= 1.15) photoRatio = 0.45;
  else if (aspect <= 0.85) photoRatio = 0.62;

  const canvasW = Math.min(1400, Math.max(900, srcW));
  const scaledPhotoH = Math.round((canvasW / srcW) * srcH);
  let panelH = Math.round(scaledPhotoH * ((1 - photoRatio) / photoRatio));
  panelH = Math.max(320, Math.min(720, panelH));
  const canvasH = scaledPhotoH + panelH;

  const top = await sharp(photoBytes)
    .resize(canvasW, scaledPhotoH, { fit: 'cover' })
    .jpeg({ quality: 92 })
    .toBuffer();

  const panel = await sharp(panelBytes)
    .resize(canvasW, panelH, { fit: 'cover' })
    .png()
    .toBuffer();

  return sharp({
    create: {
      width: canvasW,
      height: canvasH,
      channels: 3,
      background: '#F3F0E8',
    },
  })
    .composite([
      { input: top, top: 0, left: 0 },
      { input: panel, top: scaledPhotoH, left: 0 },
    ])
    .jpeg({ quality: 92 })
    .toBuffer();
}

async function processJob(job) {
  const { id, sourceObjectKey } = job;
  console.log(`[job ${id}] start ${sourceObjectKey}`);
  await progress(id, { status: 'understanding', progress: 20 });

  const skillPrompt = await readSkillPrompt();
  const sourceBytes = await loadSourceBuffer(sourceObjectKey);
  const understood = await understandAndPrompt(sourceBytes, skillPrompt);

  await progress(id, {
    status: 'generating',
    progress: 45,
    titleEn: understood.titleEn,
    subtitleEn: understood.subtitleEn,
    abstractPrompt: understood.abstractPrompt,
  });

  const meta = await sharp(sourceBytes).metadata();
  const panelW = 1024;
  const panelH = 640;
  const panelBytes = await generateAbstractPanel(
    id,
    sourceBytes,
    understood.abstractPrompt,
    panelW,
    panelH,
  );

  await progress(id, { status: 'composing', progress: 80 });
  const finalBytes = await composePostcard(sourceBytes, panelBytes);

  await progress(id, { status: 'uploading_result', progress: 92 });
  const resultKey = `posters/${job.userId}/result/${id}.jpg`;
  const outPath = path.join(LOCAL_UPLOAD_ROOT, resultKey);
  await fs.mkdir(path.dirname(outPath), { recursive: true });
  await fs.writeFile(outPath, finalBytes);

  await progress(id, {
    status: 'completed',
    progress: 100,
    titleEn: understood.titleEn,
    subtitleEn: understood.subtitleEn,
    abstractPrompt: understood.abstractPrompt,
    resultObjectKey: resultKey,
    resultBucket: 'posters',
    resultUrl: `/v1/poster/jobs/${id}/result`,
  });
  console.log(`[job ${id}] completed → ${resultKey} (w≈${meta.width})`);
}

async function loop() {
  console.log(`poster-editorial worker listening → ${API_BASE} mock=${MOCK}`);
  for (;;) {
    try {
      const jobs = await api('/v1/internal/poster/jobs/claim?limit=1');
      if (Array.isArray(jobs) && jobs.length > 0) {
        for (const job of jobs) {
          try {
            await processJob(job);
          } catch (err) {
            console.error(`[job ${job.id}] failed`, err);
            await progress(job.id, {
              status: 'failed',
              progress: 100,
              errorCode: 'worker_failed',
              errorMessage: String(err?.message || err).slice(0, 500),
            }).catch(() => {});
          }
        }
      }
    } catch (err) {
      console.error('poll error', err.message || err);
    }
    await new Promise((r) => setTimeout(r, POLL_MS));
  }
}

loop();
