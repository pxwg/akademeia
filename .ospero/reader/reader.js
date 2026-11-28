(() => {
  const stack = document.querySelector(".zk-stack");
  if (!stack) return;

  const wide = matchMedia("(min-width: 801px)");
  const hoverable = matchMedia("(hover: hover) and (pointer: fine)");
  const OBSCURE_MARGIN = 80;

  // Canonical immutable snapshots of every card (never inherit live toggle state).
  const cards = new Map();
  const homePane = stack.querySelector(":scope > .zk-pane");
  const homeArticle = homePane?.querySelector(":scope > article")?.cloneNode(true);
  if (homeArticle) cards.set("home", homeArticle);
  for (const template of document.querySelectorAll("template[data-id]")) {
    const article = template.content.firstElementChild;
    if (article) cards.set(template.dataset.id, article);
  }

  const manifestEl = document.getElementById("zk-manifest");
  const manifest = manifestEl ? JSON.parse(manifestEl.textContent || "[]") : [];
  const entries = new Map();
  for (const entry of manifest) entries.set(entry.id, entry);

  const panes = () => [...stack.querySelectorAll(":scope > .zk-pane")];
  const spineWidth = () =>
    parseFloat(getComputedStyle(stack).getPropertyValue("--zk-spine")) || 40;

  function titleOf(id, fallbackPane) {
    const entry = entries.get(id);
    if (entry?.title) return entry.title;
    const h1 = fallbackPane?.querySelector("article h1");
    if (!h1) return id;
    const clone = h1.cloneNode(true);
    clone.querySelectorAll(".slug").forEach(el => el.remove());
    return clone.textContent.trim() || id;
  }

  // ---- Stack layout & Andy Matuschak geometry ------------------------------

  function focusPane(pane, smooth = true) {
    if (!pane || !wide.matches) return;
    const all = panes();
    const i = all.indexOf(pane);
    if (i < 0) return;
    const spine = spineWidth();
    const start = all.slice(0, i).reduce((sum, p) => sum + p.offsetWidth, 0);
    const lo = start + pane.offsetWidth + (all.length - 1 - i) * spine - stack.clientWidth;
    const hi = start - i * spine;
    const left = Math.max(Math.min(stack.scrollLeft, hi), Math.min(lo, hi));
    stack.scrollTo({ left: Math.max(0, left), behavior: smooth ? "smooth" : "auto" });
  }

  function layout() {
    const all = panes();
    all.forEach((pane, i) => {
      pane.style.setProperty("--i", String(i));
      pane.style.setProperty("--n", String(all.length));
    });
    const spine = spineWidth();
    const edge = stack.getBoundingClientRect().right;
    const lefts = all.map(p => p.getBoundingClientRect().left);
    all.forEach((pane, i) => {
      const visible = (lefts[i + 1] ?? edge) - lefts[i];
      const covering = wide.matches && i > 0 && lefts[i] < lefts[i - 1] + all[i - 1].offsetWidth - 1;
      const obscured = wide.matches && visible < spine + OBSCURE_MARGIN;
      pane.classList.toggle("is-obscured", obscured);
      pane.classList.toggle("is-overlay", wide.matches && (covering || (obscured && i > 0)));
      const article = pane.querySelector(":scope > article");
      if (article) article.inert = obscured;
      const btn = pane.querySelector(":scope > .zk-spine");
      if (btn) btn.tabIndex = obscured ? 0 : -1;
    });
  }

  function decorate(pane) {
    if (pane.querySelector(":scope > .zk-spine")) return;
    const spine = document.createElement("button");
    spine.className = "zk-spine";
    spine.type = "button";
    spine.tabIndex = -1;
    spine.textContent = titleOf(pane.dataset.node || "", pane);
    spine.addEventListener("click", () => focusPane(pane));
    pane.prepend(spine);
  }

  function reveal(pane) {
    requestAnimationFrame(() => requestAnimationFrame(() => pane.classList.remove("is-hidden")));
  }

  function makePane(id, animate = true) {
    const pane = document.createElement("section");
    pane.className = animate ? "zk-pane is-hidden" : "zk-pane";
    pane.dataset.node = id;
    const source = cards.get(id);
    if (source) pane.append(source.cloneNode(true));
    decorate(pane);
    return pane;
  }

  function findPane(id) {
    return panes().find(p => p.dataset.node === id);
  }

  function openCard(id, { originPane } = {}) {
    if (!cards.has(id)) return;
    const all = panes();
    const existing = findPane(id);
    if (wide.matches && existing) {
      focusPane(existing);
      return;
    }
    let path;
    if (id === "home") {
      path = [];
    } else if (existing) {
      path = all.slice(1, all.indexOf(existing) + 1).map(p => p.dataset.node);
    } else {
      const after = originPane ? all.indexOf(originPane) : all.length - 1;
      const prefix = all.slice(1, Math.max(0, after) + 1).map(p => p.dataset.node);
      path = [...prefix, id];
    }
    const nextHash = path.length ? "#stack=" + path.map(encodeURIComponent).join(",") : "#";
    if (location.hash === nextHash || (nextHash === "#" && location.hash === "")) {
      restore(false);
    } else {
      location.hash = nextHash;
    }
  }

  function restore(initial = false) {
    const route = new URLSearchParams(location.hash.slice(1));
    const stackIds = (route.get("stack") || "")
      .split(",")
      .map(s => s.trim())
      .filter(id => id && id !== "home" && cards.has(id));
    const wanted = ["home", ...new Set(stackIds)];
    const current = panes();
    let keep = 1;
    while (keep < wanted.length && current[keep]?.dataset.node === wanted[keep]) keep++;
    current.slice(keep).forEach(p => p.remove());
    const added = [];
    for (const id of wanted.slice(keep)) {
      const pane = makePane(id, !initial);
      stack.append(pane);
      if (!initial) added.push(pane);
    }
    layout();
    added.forEach(reveal);
    const last = stack.lastElementChild;
    focusPane(last, !initial);
    if (initial) layout();
    if (!wide.matches) window.scrollTo(0, 0);
  }

  // ---- Lazy expansion of embedded & backmatter cards -----------------------

  function expandInclude(details) {
    if (!details.open || details.dataset.includeState) return;
    const id = details.dataset.embed;
    if (!id || !cards.has(id)) return;

    const ownWrapper = details.closest("section.block[data-zk-node]");
    let cyclic = false;
    for (let parent = ownWrapper?.parentElement ?? details.parentElement; parent; parent = parent.parentElement) {
      if (parent instanceof HTMLDetailsElement && !parent.open) return;
      if (parent.dataset.zkNode === id || parent.dataset.embed === id) {
        cyclic = true;
        break;
      }
    }

    if (cyclic) {
      const box = document.createElement("div");
      box.setAttribute("data-zk-main-copy", "");
      const p = document.createElement("p");
      const a = document.createElement("a");
      a.href = id === "home" ? "#" : "#stack=" + encodeURIComponent(id);
      a.dataset.card = id;
      a.textContent = `打开卡片 [${id}]`;
      p.append(a);
      box.append(p);
      details.append(box);
      details.dataset.includeState = "cycle";
      return;
    }

    const canonical = cards.get(id);
    const sourceMain = canonical?.querySelector("[data-zk-main]");
    if (!sourceMain) return;
    const main = sourceMain.cloneNode(true);
    const delta = Number(details.dataset.zkLevel || 2) - 1;
    if (delta !== 0) {
      for (const heading of main.querySelectorAll("h1,h2,h3,h4,h5,h6")) {
        const level = Number(heading.getAttribute("aria-level") ?? heading.tagName.slice(1)) + delta;
        const replacement = document.createElement(`h${Math.min(6, Math.max(1, level))}`);
        for (const attr of heading.attributes) replacement.setAttribute(attr.name, attr.value);
        if (level > 6) replacement.setAttribute("aria-level", String(level));
        replacement.append(...heading.childNodes);
        heading.replaceWith(replacement);
      }
      for (const child of main.querySelectorAll("[data-zk-level]")) {
        child.dataset.zkLevel = String(Number(child.dataset.zkLevel) + delta);
      }
    }
    main.removeAttribute("data-zk-main");
    main.setAttribute("data-zk-main-copy", "");
    details.append(main);
    details.dataset.includeState = "ready";
  }

  document.addEventListener("toggle", event => {
    const target = event.target;
    if (target instanceof HTMLDetailsElement && target.open && target.matches("details[data-embed]")) {
      expandInclude(target);
    }
  }, true);

  // ---- Hover previews & about metadata -------------------------------------

  function makeNoteLink(id) {
    const span = document.createElement("span");
    span.className = "zk-link";
    span.dataset.zkTarget = id;
    const a = document.createElement("a");
    a.href = id === "home" ? "#" : "#stack=" + encodeURIComponent(id);
    a.dataset.card = id;
    a.textContent = entries.get(id)?.title || id;
    span.append(a);
    return span;
  }

  function buildAboutPreview(id) {
    const record = entries.get(id);
    if (!record) return null;
    const list = document.createElement("dl");
    list.className = "zk-about";
    const row = (term, node) => {
      if (!node) return;
      const dt = document.createElement("dt");
      dt.textContent = term;
      const dd = document.createElement("dd");
      dd.append(node);
      list.append(dt, dd);
    };
    const idCode = document.createElement("code");
    idCode.textContent = record.id;
    row("id", idCode);
    if (Array.isArray(record.tags) && record.tags.length > 0) {
      row("tags", document.createTextNode(record.tags.join(", ")));
    }
    if (Array.isArray(record.context) && record.context.length > 0) {
      const frag = document.createDocumentFragment();
      record.context.forEach((cid, i) => {
        if (i > 0) frag.append(", ");
        frag.append(makeNoteLink(cid));
      });
      row("context", frag);
    }
    row("backlinks", document.createTextNode(String(record.backlinks?.length ?? 0)));
    row("links", document.createTextNode(String(record.links?.length ?? 0)));
    return list;
  }

  function buildCardPreview(cardId) {
    const article = cards.get(cardId);
    const section = article?.querySelector("section[data-zk-node]");
    if (!section) return null;
    const clone = section.cloneNode(true);
    clone.querySelectorAll("footer").forEach(el => el.remove());
    const outer = clone.querySelector(":scope > details");
    if (outer) outer.open = true;
    return clone;
  }

  function initPreview() {
    const popover = document.createElement("aside");
    popover.className = "zk-preview";
    popover.hidden = true;
    document.body.append(popover);

    let session;

    const paneSource = target => {
      if (!(target instanceof Element) || !target.closest(".zk-pane")) return undefined;
      const link = target.closest("a[data-card]");
      if (!link) return undefined;
      const cardId = link.dataset.card;
      if (!cardId || !cards.has(cardId)) return undefined;
      const wrapper = link.closest("[data-zk-target]");
      const explicitSource = wrapper?.dataset.zkSource;
      const enclosingNode = link.closest("[data-zk-node]")?.dataset.zkNode;
      const isSelf = explicitSource === cardId || (!explicitSource && enclosingNode === cardId);
      return {
        element: link,
        load: () => (isSelf ? buildAboutPreview(cardId) : buildCardPreview(cardId)),
      };
    };

    const inPopover = target => target instanceof Node && !popover.hidden && popover.contains(target);
    const clearTimers = active => {
      clearTimeout(active.showTimer);
      clearTimeout(active.leaveTimer);
    };
    const end = () => {
      if (session) clearTimers(session);
      session = undefined;
      popover.hidden = true;
    };
    const cancel = () => {
      if (!session) return;
      clearTimers(session);
      session.phase = "cancelled";
      popover.hidden = true;
    };
    const place = link => {
      const box = link.getBoundingClientRect();
      const width = Math.min(popover.offsetWidth, innerWidth - 16);
      popover.style.left = `${Math.max(8, Math.min(box.left, innerWidth - width - 8))}px`;
      const below = innerHeight - box.bottom > popover.offsetHeight + 12 || box.top < innerHeight / 2;
      popover.style.top = below ? `${box.bottom + 6}px` : "";
      popover.style.bottom = below ? "" : `${innerHeight - box.top + 6}px`;
    };
    const begin = source => {
      end();
      const active = {
        source,
        origin: source.element.closest(".zk-pane"),
        phase: "waiting",
      };
      session = active;
      active.showTimer = window.setTimeout(() => {
        if (session !== active || session.phase !== "waiting") return;
        const preview = source.load();
        if (!preview || !source.element.isConnected) { end(); return; }
        popover.replaceChildren(preview);
        active.phase = "visible";
        popover.hidden = false;
        popover.scrollTop = 0;
        place(source.element);
      }, 350);
    };

    document.addEventListener("mouseover", event => {
      if (!hoverable.matches) return;
      if (inPopover(event.target)) {
        if (session) clearTimeout(session.leaveTimer);
        return;
      }
      const source = paneSource(event.target);
      if (!source) return;
      if (session?.source.element === source.element) {
        clearTimeout(session.leaveTimer);
        return;
      }
      begin(source);
    });

    document.addEventListener("mouseout", event => {
      const active = session;
      if (!active) return;
      const fromSource = paneSource(event.target)?.element === active.source.element;
      if (!fromSource && !inPopover(event.target)) return;
      if (paneSource(event.relatedTarget)?.element === active.source.element || inPopover(event.relatedTarget)) return;
      if (active.phase !== "visible") { end(); return; }
      clearTimeout(active.leaveTimer);
      active.leaveTimer = window.setTimeout(() => {
        if (session === active) end();
      }, 180);
    });

    popover.addEventListener("click", event => {
      const link = event.target.closest("a[data-card]");
      const origin = session?.origin;
      end();
      if (!link || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
      event.preventDefault();
      openCard(link.dataset.card, { originPane: origin });
    });

    document.addEventListener("click", event => {
      if (!session || inPopover(event.target)) return;
      const onSource = paneSource(event.target)?.element === session.source.element;
      if (onSource) cancel();
      else end();
    }, true);

    window.addEventListener("blur", end);
    document.addEventListener("visibilitychange", () => { if (document.hidden) end(); });
    hoverable.addEventListener("change", () => { if (!hoverable.matches) end(); });
  }

  // ---- Search palette (⌘K / Ctrl+K / `/`) ----------------------------------

  function initPalette() {
    const dialog = document.querySelector(".zk-palette");
    if (!dialog) return;
    const input = dialog.querySelector("input");
    const list = dialog.querySelector("ul");
    let results = [];
    let selected = 0;

    const fold = text => String(text || "").normalize("NFKD").toLowerCase();

    const render = () => {
      const terms = fold(input.value).split(/\s+/).filter(Boolean);
      results = manifest
        .filter(entry => {
          if (terms.length === 0) return true;
          const hay = fold(`${entry.title} ${entry.id} ${(entry.tags || []).join(" ")}`);
          return terms.every(t => hay.includes(t));
        })
        .slice(0, 50);
      selected = Math.min(selected, Math.max(0, results.length - 1));
      if (results.length === 0) {
        const empty = document.createElement("li");
        empty.className = "empty";
        empty.textContent = "无匹配卡片";
        list.replaceChildren(empty);
        return;
      }
      list.replaceChildren(...results.map((entry, i) => {
        const item = document.createElement("li");
        item.setAttribute("role", "option");
        item.setAttribute("aria-selected", String(i === selected));
        const titleSpan = document.createElement("span");
        titleSpan.className = "title";
        titleSpan.textContent = entry.title;
        const idSpan = document.createElement("span");
        idSpan.className = "id";
        idSpan.textContent = entry.id;
        item.append(titleSpan, idSpan);
        item.addEventListener("mousemove", () => { if (selected !== i) { selected = i; mark(); } });
        item.addEventListener("click", () => choose(entry));
        return item;
      }));
    };

    const mark = () => {
      [...list.children].forEach((item, i) => {
        item.setAttribute("aria-selected", String(i === selected));
        if (i === selected) item.scrollIntoView({ block: "nearest" });
      });
    };

    const choose = entry => {
      dialog.close();
      openCard(entry.id);
    };

    const show = () => {
      input.value = "";
      selected = 0;
      render();
      dialog.showModal();
      input.focus();
    };

    input.addEventListener("input", () => { selected = 0; render(); });
    input.addEventListener("keydown", event => {
      if (event.key === "ArrowDown" || event.key === "ArrowUp") {
        event.preventDefault();
        if (results.length === 0) return;
        const step = event.key === "ArrowDown" ? 1 : -1;
        selected = (selected + step + results.length) % results.length;
        mark();
      } else if (event.key === "Enter" && results[selected]) {
        event.preventDefault();
        choose(results[selected]);
      }
    });
    dialog.addEventListener("click", event => { if (event.target === dialog) dialog.close(); });
    document.querySelector(".zk-search")?.addEventListener("click", show);
    document.addEventListener("keydown", event => {
      const typing = event.target instanceof Element && event.target.closest("input, textarea, [contenteditable]");
      if ((event.key.toLowerCase() === "k" && (event.metaKey || event.ctrlKey)) || (event.key === "/" && !typing)) {
        event.preventDefault();
        dialog.open ? dialog.close() : show();
      }
    });
  }

  // ---- Wire up stack clicks, spine hover destination & top bar -------------

  stack.addEventListener("click", event => {
    const link = event.target.closest("a[data-card]");
    if (!link || event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    openCard(link.dataset.card, { originPane: link.closest(".zk-pane") });
  });

  stack.addEventListener("mouseover", event => {
    const link = event.target.closest("a[data-card]");
    if (link) findPane(link.dataset.card)?.classList.add("is-destination");
  });
  stack.addEventListener("mouseout", event => {
    const link = event.target.closest("a[data-card]");
    if (link) findPane(link.dataset.card)?.classList.remove("is-destination");
  });

  document.querySelector(".zk-home")?.addEventListener("click", event => {
    if (event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    if (location.hash && location.hash !== "#") location.hash = "#";
    else focusPane(panes()[0]);
  });

  if (homePane) decorate(homePane);
  stack.addEventListener("scroll", () => requestAnimationFrame(layout), { passive: true });
  window.addEventListener("resize", layout);
  wide.addEventListener("change", layout);
  window.addEventListener("hashchange", () => restore(false));

  initPreview();
  initPalette();
  restore(true);
})();
