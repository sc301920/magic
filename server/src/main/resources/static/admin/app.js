const API = "";
const TITLES = {
  users: "用户管理",
  orders: "用户订单",
  help: "帮助列表",
  feedbacks: "反馈列表",
  plans: "订阅套餐配置",
  photos: "用户照片审核",
  travels: "用户旅行记录",
};

const state = {
  token: localStorage.getItem("admin_token") || "",
  admin: JSON.parse(localStorage.getItem("admin_user") || "null"),
  page: "users",
  query: {},
  pageIndex: 0,
};

const $ = (id) => document.getElementById(id);

function authHeaders() {
  return {
    "Content-Type": "application/json",
    Authorization: `Bearer ${state.token}`,
  };
}

async function api(path, options = {}) {
  const res = await fetch(API + path, {
    ...options,
    headers: { ...authHeaders(), ...(options.headers || {}) },
  });
  if (res.status === 401 || res.status === 403) {
    logout(false);
    throw new Error("登录已失效，请重新登录");
  }
  if (res.status === 204) return null;
  const text = await res.text();
  const data = text ? JSON.parse(text) : null;
  if (!res.ok) {
    throw new Error((data && (data.message || data.error)) || `请求失败 ${res.status}`);
  }
  return data;
}

function fmtTime(v) {
  if (!v) return "-";
  try {
    return new Date(v).toLocaleString();
  } catch {
    return v;
  }
}

function money(cents) {
  return `¥${((cents || 0) / 100).toFixed(2)}`;
}

function badge(status) {
  const s = (status || "").toUpperCase();
  let cls = "";
  if (["PASS", "REPLIED", "SUCCEEDED", "ACTIVE"].includes(s)) cls = "ok";
  else if (["PENDING", "OPEN", "TRIALING"].includes(s)) cls = "warn";
  else if (["BLOCK", "FAILED", "DISABLED"].includes(s)) cls = "danger";
  return `<span class="badge ${cls}">${status || "-"}</span>`;
}

function showLogin() {
  $("login-view").hidden = false;
  $("app-view").hidden = true;
}

function showApp() {
  $("login-view").hidden = true;
  $("app-view").hidden = false;
  $("admin-name").textContent = state.admin
    ? `${state.admin.displayName || "管理员"}（${state.admin.phone || ""}）`
    : "";
  render();
}

function logout(clearUi = true) {
  state.token = "";
  state.admin = null;
  localStorage.removeItem("admin_token");
  localStorage.removeItem("admin_user");
  if (clearUi) showLogin();
}

$("login-form").addEventListener("submit", async (e) => {
  e.preventDefault();
  const err = $("login-error");
  err.hidden = true;
  try {
    const data = await fetch(API + "/v1/admin/auth/login", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        phone: $("login-phone").value.trim(),
        countryCode: "CN",
        password: $("login-password").value,
      }),
    }).then(async (res) => {
      const body = await res.json();
      if (!res.ok) throw new Error(body.message || "登录失败");
      return body;
    });
    state.token = data.accessToken;
    state.admin = data.admin;
    localStorage.setItem("admin_token", state.token);
    localStorage.setItem("admin_user", JSON.stringify(state.admin));
    showApp();
  } catch (ex) {
    err.textContent = ex.message;
    err.hidden = false;
  }
});

$("logout-btn").addEventListener("click", () => logout());
$("modal-close").addEventListener("click", () => ($("modal").hidden = true));
$("modal").addEventListener("click", (e) => {
  if (e.target.id === "modal") $("modal").hidden = true;
});

document.querySelectorAll("#nav button").forEach((btn) => {
  btn.addEventListener("click", () => {
    state.page = btn.dataset.page;
    state.pageIndex = 0;
    state.query = {};
    document.querySelectorAll("#nav button").forEach((b) => b.classList.toggle("active", b === btn));
    render();
  });
});

function openModal(title, html) {
  $("modal-title").textContent = title;
  $("modal-body").innerHTML = html;
  $("modal").hidden = false;
}

function toolbarSearch(placeholder, extraHtml = "") {
  $("toolbar").innerHTML = `
    <input id="q" placeholder="${placeholder}" value="${state.query.keyword || ""}" style="min-width:220px" />
    ${extraHtml}
    <button id="search-btn">查询</button>
  `;
  $("search-btn").onclick = () => {
    state.query.keyword = $("q").value.trim();
    const status = $("status");
    if (status) state.query.status = status.value;
    const role = $("role");
    if (role) state.query.role = role.value;
    state.pageIndex = 0;
    render();
  };
}

function pager(totalPages) {
  return `
    <div class="pager">
      <button class="ghost" id="prev" ${state.pageIndex <= 0 ? "disabled" : ""}>上一页</button>
      <span class="muted">第 ${state.pageIndex + 1} / ${Math.max(totalPages, 1)} 页</span>
      <button class="ghost" id="next" ${state.pageIndex + 1 >= totalPages ? "disabled" : ""}>下一页</button>
    </div>
  `;
}

function bindPager(totalPages) {
  const prev = $("prev");
  const next = $("next");
  if (prev) prev.onclick = () => { state.pageIndex = Math.max(0, state.pageIndex - 1); render(); };
  if (next) next.onclick = () => {
    if (state.pageIndex + 1 < totalPages) {
      state.pageIndex += 1;
      render();
    }
  };
}

async function render() {
  $("page-title").textContent = TITLES[state.page] || "";
  $("content").innerHTML = `<p class="muted">加载中…</p>`;
  try {
    if (state.page === "users") await renderUsers();
    else if (state.page === "orders") await renderOrders();
    else if (state.page === "help") await renderHelp();
    else if (state.page === "feedbacks") await renderFeedbacks();
    else if (state.page === "plans") await renderPlans();
    else if (state.page === "photos") await renderPhotos();
    else if (state.page === "travels") await renderTravels();
  } catch (ex) {
    $("content").innerHTML = `<p class="error">${ex.message}</p>`;
  }
}

async function renderUsers() {
  toolbarSearch("昵称 / 手机号", `
    <select id="role">
      <option value="">全部角色</option>
      <option value="USER" ${state.query.role === "USER" ? "selected" : ""}>USER</option>
      <option value="ADMIN" ${state.query.role === "ADMIN" ? "selected" : ""}>ADMIN</option>
    </select>
  `);
  const data = await api(`/v1/admin/users?page=${state.pageIndex}&size=20&keyword=${encodeURIComponent(state.query.keyword || "")}&role=${encodeURIComponent(state.query.role || "")}`);
  $("content").innerHTML = `
    <div class="table-wrap"><table>
      <thead><tr><th>昵称</th><th>手机号</th><th>角色</th><th>状态</th><th>注册完成</th><th>创建时间</th><th>操作</th></tr></thead>
      <tbody>
        ${data.items.map((u) => `
          <tr>
            <td>${u.displayName || "-"}</td>
            <td>${u.phone || "-"}</td>
            <td>${badge(u.role)}</td>
            <td>${u.disabled ? badge("DISABLED") : badge("ACTIVE")}</td>
            <td>${u.registrationCompleted ? "是" : "否"}</td>
            <td>${fmtTime(u.createdAt)}</td>
            <td class="row-actions">
              <button class="ghost" data-act="toggle" data-id="${u.id}" data-disabled="${u.disabled}">${u.disabled ? "启用" : "禁用"}</button>
              <button class="ghost" data-act="role" data-id="${u.id}" data-role="${u.role}">切角色</button>
            </td>
          </tr>`).join("")}
      </tbody>
    </table></div>
    ${pager(data.totalPages)}
  `;
  bindPager(data.totalPages);
  $("content").querySelectorAll("[data-act=toggle]").forEach((btn) => {
    btn.onclick = async () => {
      const disabled = btn.dataset.disabled !== "true";
      await api(`/v1/admin/users/${btn.dataset.id}`, {
        method: "PUT",
        body: JSON.stringify({ disabled }),
      });
      render();
    };
  });
  $("content").querySelectorAll("[data-act=role]").forEach((btn) => {
    btn.onclick = async () => {
      const role = btn.dataset.role === "ADMIN" ? "USER" : "ADMIN";
      if (!confirm(`确认将角色改为 ${role}？`)) return;
      await api(`/v1/admin/users/${btn.dataset.id}`, {
        method: "PUT",
        body: JSON.stringify({ role }),
      });
      render();
    };
  });
}

async function renderOrders() {
  toolbarSearch("用户昵称 / 手机号", `
    <select id="status">
      <option value="">全部状态</option>
      ${["pending","succeeded","failed","refunded"].map((s) =>
        `<option value="${s}" ${state.query.status === s ? "selected" : ""}>${s}</option>`).join("")}
    </select>
  `);
  const data = await api(`/v1/admin/orders?page=${state.pageIndex}&size=20&keyword=${encodeURIComponent(state.query.keyword || "")}&status=${encodeURIComponent(state.query.status || "")}`);
  $("content").innerHTML = `
    <div class="table-wrap"><table>
      <thead><tr><th>用户</th><th>套餐</th><th>周期</th><th>金额</th><th>渠道</th><th>状态</th><th>支付时间</th></tr></thead>
      <tbody>
        ${data.items.map((o) => `
          <tr>
            <td>${o.userName || "-"}<div class="muted">${o.userPhone || ""}</div></td>
            <td>${o.tier}</td>
            <td>${o.billingCycle || "-"}</td>
            <td>${money(o.amountCents)}</td>
            <td>${o.paymentChannel || "-"}</td>
            <td>${badge(o.status)}</td>
            <td>${fmtTime(o.paidAt || o.createdAt)}</td>
          </tr>`).join("") || `<tr><td colspan="7" class="muted">暂无订单（用户订阅成功后会写入）</td></tr>`}
      </tbody>
    </table></div>
    ${pager(data.totalPages)}
  `;
  bindPager(data.totalPages);
}

async function renderHelp() {
  $("toolbar").innerHTML = `<button id="add-help">新增帮助</button>`;
  $("add-help").onclick = () => editHelp();
  const items = await api("/v1/admin/help");
  $("content").innerHTML = `
    <div class="table-wrap"><table>
      <thead><tr><th>分类</th><th>问题</th><th>排序</th><th>发布</th><th>更新时间</th><th>操作</th></tr></thead>
      <tbody>
        ${items.map((h) => `
          <tr>
            <td>${h.section}</td>
            <td>${h.question}<div class="muted">${(h.answer || "").slice(0, 60)}${(h.answer || "").length > 60 ? "…" : ""}</div></td>
            <td>${h.sortOrder}</td>
            <td>${h.published ? badge("PASS") : badge("PENDING")}</td>
            <td>${fmtTime(h.updatedAt)}</td>
            <td class="row-actions">
              <button class="ghost" data-edit="${h.id}">编辑</button>
              <button class="danger" data-del="${h.id}">删除</button>
            </td>
          </tr>`).join("")}
      </tbody>
    </table></div>
  `;
  $("content").querySelectorAll("[data-edit]").forEach((btn) => {
    const item = items.find((x) => x.id === btn.dataset.edit);
    btn.onclick = () => editHelp(item);
  });
  $("content").querySelectorAll("[data-del]").forEach((btn) => {
    btn.onclick = async () => {
      if (!confirm("确认删除该帮助条目？")) return;
      await api(`/v1/admin/help/${btn.dataset.del}`, { method: "DELETE" });
      render();
    };
  });
}

function editHelp(item) {
  openModal(item ? "编辑帮助" : "新增帮助", `
    <form id="help-form" class="form-grid">
      <label>分类<input name="section" value="${item?.section || ""}" required /></label>
      <label>问题<input name="question" value="${item?.question || ""}" required /></label>
      <label>回答<textarea name="answer" required>${item?.answer || ""}</textarea></label>
      <label>排序<input name="sortOrder" type="number" value="${item?.sortOrder ?? 0}" /></label>
      <label>发布
        <select name="published">
          <option value="true" ${!item || item.published ? "selected" : ""}>是</option>
          <option value="false" ${item && !item.published ? "selected" : ""}>否</option>
        </select>
      </label>
      <button type="submit">保存</button>
    </form>
  `);
  $("help-form").onsubmit = async (e) => {
    e.preventDefault();
    const fd = new FormData(e.target);
    const body = {
      section: fd.get("section"),
      question: fd.get("question"),
      answer: fd.get("answer"),
      sortOrder: Number(fd.get("sortOrder") || 0),
      published: fd.get("published") === "true",
    };
    if (item) await api(`/v1/admin/help/${item.id}`, { method: "PUT", body: JSON.stringify(body) });
    else await api("/v1/admin/help", { method: "POST", body: JSON.stringify(body) });
    $("modal").hidden = true;
    render();
  };
}

async function renderFeedbacks() {
  toolbarSearch("内容 / 用户", `
    <select id="status">
      <option value="">全部状态</option>
      ${["OPEN","REPLIED","CLOSED"].map((s) =>
        `<option value="${s}" ${state.query.status === s ? "selected" : ""}>${s}</option>`).join("")}
    </select>
  `);
  const data = await api(`/v1/admin/feedbacks?page=${state.pageIndex}&size=20&keyword=${encodeURIComponent(state.query.keyword || "")}&status=${encodeURIComponent(state.query.status || "")}`);
  $("content").innerHTML = `
    <div class="table-wrap"><table>
      <thead><tr><th>用户</th><th>反馈内容</th><th>状态</th><th>客服回复</th><th>时间</th><th>操作</th></tr></thead>
      <tbody>
        ${data.items.map((f) => `
          <tr>
            <td>${f.userName || "-"}<div class="muted">${f.userPhone || ""}</div></td>
            <td>${f.content}</td>
            <td>${badge(f.status)}</td>
            <td>${f.reply || "<span class='muted'>未回复</span>"}</td>
            <td>${fmtTime(f.createdAt)}</td>
            <td><button class="ghost" data-reply="${f.id}">回复</button></td>
          </tr>`).join("")}
      </tbody>
    </table></div>
    ${pager(data.totalPages)}
  `;
  bindPager(data.totalPages);
  $("content").querySelectorAll("[data-reply]").forEach((btn) => {
    const item = data.items.find((x) => x.id === btn.dataset.reply);
    btn.onclick = () => {
      openModal("回复反馈", `
        <div class="form-grid">
          <div class="panel" style="padding:12px">${item.content}</div>
          <label>回复内容<textarea id="reply-text">${item.reply || ""}</textarea></label>
          <button id="save-reply">提交回复</button>
        </div>
      `);
      $("save-reply").onclick = async () => {
        await api(`/v1/admin/feedbacks/${item.id}/reply`, {
          method: "POST",
          body: JSON.stringify({ reply: $("reply-text").value }),
        });
        $("modal").hidden = true;
        render();
      };
    };
  });
}

async function renderPlans() {
  $("toolbar").innerHTML = "";
  const plans = await api("/v1/admin/plans");
  $("content").innerHTML = `
    <div class="grid-cards">
      ${plans.map((p) => `
        <div class="card">
          <div><strong>${p.name}</strong> <span class="badge">${p.tier}</span></div>
          <div class="muted">${p.tagline || ""}</div>
          <div>年费 ${money(p.yearlyPriceCents)} / 月费 ${money(p.monthlyPriceCents)}</div>
          <div>每城照片：${p.maxPhotosPerLocation ?? "不限"} · 海报模板：${p.posterTemplates}</div>
          <div>状态：${p.active ? badge("ACTIVE") : badge("DISABLED")}</div>
          <button data-edit="${p.tier}">编辑配置</button>
        </div>`).join("")}
    </div>
  `;
  $("content").querySelectorAll("[data-edit]").forEach((btn) => {
    const p = plans.find((x) => x.tier === btn.dataset.edit);
    btn.onclick = () => {
      openModal(`编辑套餐 ${p.tier}`, `
        <form id="plan-form" class="form-grid">
          <label>名称<input name="name" value="${p.name}" /></label>
          <label>标语<input name="tagline" value="${p.tagline || ""}" /></label>
          <label>年费（分）<input name="yearlyPriceCents" type="number" value="${p.yearlyPriceCents}" /></label>
          <label>月费（分）<input name="monthlyPriceCents" type="number" value="${p.monthlyPriceCents}" /></label>
          <label>原价年费（分）<input name="originalYearlyPriceCents" type="number" value="${p.originalYearlyPriceCents ?? ""}" /></label>
          <label>每城照片上限<input name="maxPhotosPerLocation" type="number" value="${p.maxPhotosPerLocation ?? ""}" /></label>
          <label>海报模板数（-1=全部）<input name="posterTemplates" type="number" value="${p.posterTemplates}" /></label>
          <label>AI 旅行摘要
            <select name="aiTravelSummary">
              <option value="true" ${p.aiTravelSummary ? "selected" : ""}>开启</option>
              <option value="false" ${!p.aiTravelSummary ? "selected" : ""}>关闭</option>
            </select>
          </label>
          <label>上架
            <select name="active">
              <option value="true" ${p.active ? "selected" : ""}>是</option>
              <option value="false" ${!p.active ? "selected" : ""}>否</option>
            </select>
          </label>
          <button type="submit">保存</button>
        </form>
      `);
      $("plan-form").onsubmit = async (e) => {
        e.preventDefault();
        const fd = new FormData(e.target);
        const body = Object.fromEntries(fd.entries());
        ["yearlyPriceCents","monthlyPriceCents","originalYearlyPriceCents","maxPhotosPerLocation","posterTemplates"]
          .forEach((k) => { if (body[k] !== "") body[k] = Number(body[k]); else delete body[k]; });
        body.aiTravelSummary = body.aiTravelSummary === "true";
        body.active = body.active === "true";
        await api(`/v1/admin/plans/${p.tier}`, { method: "PUT", body: JSON.stringify(body) });
        $("modal").hidden = true;
        render();
      };
    };
  });
}

async function renderPhotos() {
  toolbarSearch("用户 / 城市", `
    <select id="status">
      <option value="">全部状态</option>
      ${["PENDING","PASS","BLOCK"].map((s) =>
        `<option value="${s}" ${state.query.status === s ? "selected" : ""}>${s}</option>`).join("")}
    </select>
  `);
  if (!state.query.status && state.query.status !== "") {
    // default first load prefer PENDING
  }
  const statusParam = state.query.status ?? "PENDING";
  const statusElHint = statusParam;
  const data = await api(`/v1/admin/photos?page=${state.pageIndex}&size=12&keyword=${encodeURIComponent(state.query.keyword || "")}&status=${encodeURIComponent(state.query.status || "")}`);
  $("content").innerHTML = `
    <div class="grid-cards">
      ${data.items.map((p) => `
        <div class="card">
          <img src="${p.previewUrl}" alt="photo" onerror="this.replaceWith(Object.assign(document.createElement('div'),{className:'muted',textContent:'无法预览'}))" />
          <div><strong>${p.locationName || "-"}</strong> ${badge(p.moderationStatus)}</div>
          <div class="muted">${p.userName || "-"} · ${fmtTime(p.createdAt)}</div>
          <div class="muted">${p.moderationReason || ""}</div>
          <div class="row-actions">
            <button class="ok" data-pass="${p.id}">通过</button>
            <button class="danger" data-block="${p.id}">拒绝</button>
            <button class="warn" data-pending="${p.id}">待审</button>
          </div>
        </div>`).join("") || `<p class="muted">暂无照片</p>`}
    </div>
    ${pager(data.totalPages)}
  `;
  bindPager(data.totalPages);
  // Fix image auth: browser img can't send Authorization header. Use blob fetch.
  $("content").querySelectorAll("img").forEach(async (img) => {
    try {
      const res = await fetch(img.getAttribute("src"), { headers: { Authorization: `Bearer ${state.token}` } });
      if (!res.ok) throw new Error("fail");
      const blob = await res.blob();
      img.src = URL.createObjectURL(blob);
    } catch {
      img.replaceWith(Object.assign(document.createElement("div"), { className: "muted", textContent: "无法预览" }));
    }
  });
  const moderate = async (id, status) => {
    await api(`/v1/admin/photos/${id}/moderate`, {
      method: "POST",
      body: JSON.stringify({ status, reason: `人工审核：${status}` }),
    });
    render();
  };
  $("content").querySelectorAll("[data-pass]").forEach((b) => b.onclick = () => moderate(b.dataset.pass, "PASS"));
  $("content").querySelectorAll("[data-block]").forEach((b) => b.onclick = () => moderate(b.dataset.block, "BLOCK"));
  $("content").querySelectorAll("[data-pending]").forEach((b) => b.onclick = () => moderate(b.dataset.pending, "PENDING"));
  // sync select default visual if first paint used empty
  void statusElHint;
}

async function renderTravels() {
  toolbarSearch("城市 / 用户昵称 / 手机号", `
    <select id="status">
      <option value="">全部状态</option>
      ${["visited","wishlist","planned"].map((s) =>
        `<option value="${s}" ${state.query.status === s ? "selected" : ""}>${s}</option>`).join("")}
    </select>
  `);
  const data = await api(`/v1/admin/travels?page=${state.pageIndex}&size=20&keyword=${encodeURIComponent(state.query.keyword || "")}&status=${encodeURIComponent(state.query.status || "")}`);
  $("content").innerHTML = `
    <div class="table-wrap"><table>
      <thead><tr><th>城市</th><th>用户</th><th>状态</th><th>出行日期</th><th>随感</th><th>内容审核</th><th>创建时间</th></tr></thead>
      <tbody>
        ${data.items.map((t) => `
          <tr>
            <td>${t.name}</td>
            <td>${t.userName || "-"}<div class="muted">${t.userPhone || ""}</div></td>
            <td>${badge(t.status)}</td>
            <td>${t.visitStartDate || "-"} ~ ${t.visitEndDate || "-"}</td>
            <td>${(t.thought || "-").slice(0, 80)}</td>
            <td>${badge(t.moderationStatus)}</td>
            <td>${fmtTime(t.createdAt)}</td>
          </tr>`).join("")}
      </tbody>
    </table></div>
    ${pager(data.totalPages)}
  `;
  bindPager(data.totalPages);
}

$("modal").hidden = true;
if (state.token) showApp();
else showLogin();
