const HOSTS = [
  "youtube.com",
  "youtu.be",
  "youtube-nocookie.com",
  "youtubekids.com",
  "youtubeeducation.com",
  "googlevideo.com",
  "ytimg.com",
  "yt3.ggpht.com",
  "youtubei.googleapis.com",
  "youtube.googleapis.com",
  "youtubeembeddedplayer.googleapis.com",
  "youtube-ui.l.google.com",
  "x.com",
  "twitter.com",
  "twitter.co",
  "t.co",
  "twimg.com",
  "twttr.com",
  "pscp.tv",
  "periscope.tv",
  "ads-twitter.com",
  "instagram.com",
  "cdninstagram.com"
];

const RESOURCE_TYPES = [
  "main_frame",
  "sub_frame",
  "stylesheet",
  "script",
  "image",
  "font",
  "object",
  "xmlhttprequest",
  "ping",
  "media",
  "websocket",
  "other"
];

const BLOCKED_PAGE = "blocked.html";

function hostBlocked(hostname) {
  const h = (hostname || "").toLowerCase();
  if (!h) return false;
  return HOSTS.some((d) => h === d || h.endsWith("." + d));
}

function urlBlocked(url) {
  try {
    return hostBlocked(new URL(url).hostname);
  } catch (e) {
    return false;
  }
}

function blockRules() {
  const requestDomains = {
    id: 100,
    priority: 1,
    action: { type: "block" },
    condition: { requestDomains: HOSTS, resourceTypes: RESOURCE_TYPES }
  };
  const redirects = [
    { id: 201, urlFilter: "*://youtube.com/*" },
    { id: 202, urlFilter: "*://*.youtube.com/*" },
    { id: 203, urlFilter: "*://youtu.be/*" },
    { id: 204, urlFilter: "*://*.youtu.be/*" },
    { id: 205, urlFilter: "*://x.com/*" },
    { id: 206, urlFilter: "*://*.x.com/*" },
    { id: 207, urlFilter: "*://twitter.com/*" },
    { id: 208, urlFilter: "*://*.twitter.com/*" },
    { id: 209, urlFilter: "*://instagram.com/*" },
    { id: 210, urlFilter: "*://*.instagram.com/*" }
  ].map((r) => ({
    id: r.id,
    priority: 2,
    action: { type: "redirect", redirect: { extensionPath: `/${BLOCKED_PAGE}` } },
    condition: { urlFilter: r.urlFilter, resourceTypes: ["main_frame", "sub_frame"] }
  }));
  return [requestDomains, ...redirects];
}

let inflight = null;
let blockingOn = true;

async function setBlocking(on) {
  blockingOn = on;
  const existing = await chrome.declarativeNetRequest.getDynamicRules();
  const removeRuleIds = existing.map((r) => r.id);
  if (removeRuleIds.length) {
    await chrome.declarativeNetRequest.updateDynamicRules({ removeRuleIds });
  }
  if (on) {
    await chrome.declarativeNetRequest.updateDynamicRules({ addRules: blockRules() });
  }
}

function bounceTab(tabId, url) {
  if (!blockingOn || !urlBlocked(url)) return;
  chrome.tabs.update(tabId, { url: chrome.runtime.getURL(BLOCKED_PAGE) }).catch(() => {});
}

async function sync() {
  if (inflight) return inflight;
  inflight = (async () => {
    let mode = "ON";
    try {
      const res = await fetch("http://127.0.0.1:18472/mode", { cache: "no-store" });
      const text = await res.text();
      const match = /^MODE=(\w+)/m.exec(text);
      if (match) mode = match[1];
    } catch (e) {
      mode = "ON";
    }
    await setBlocking(mode !== "OFF");
  })().finally(() => {
    inflight = null;
  });
  return inflight;
}

function start() {
  chrome.alarms.create("siteblock-sync", { periodInMinutes: 0.5 });
  sync();
}

chrome.webNavigation.onBeforeNavigate.addListener((details) => {
  if (details.frameId !== 0) return;
  bounceTab(details.tabId, details.url);
});
chrome.tabs.onUpdated.addListener((tabId, changeInfo) => {
  if (changeInfo.url) bounceTab(tabId, changeInfo.url);
});

chrome.runtime.onInstalled.addListener(start);
chrome.runtime.onStartup.addListener(start);
chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === "siteblock-sync") sync();
});
start();
