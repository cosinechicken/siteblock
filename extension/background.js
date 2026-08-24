const HOSTS = [
  "youtube.com",
  "youtu.be",
  "youtube-nocookie.com",
  "youtubekids.com",
  "googlevideo.com",
  "ytimg.com",
  "youtubei.googleapis.com",
  "youtube.googleapis.com",
  "youtubeembeddedplayer.googleapis.com",
  "x.com",
  "twitter.com",
  "t.co",
  "twimg.com",
  "twttr.com",
  "pscp.tv",
  "periscope.tv",
  "instagram.com",
  "cdninstagram.com"
];

const RESOURCE_TYPES = [
  "main_frame",
  "sub_frame",
  "xmlhttprequest",
  "media",
  "script",
  "image",
  "websocket",
  "other"
];

function blockRules() {
  return HOSTS.map((host, i) => ({
    id: i + 1,
    priority: 1,
    action: { type: "block" },
    condition: { urlFilter: `||${host}^`, resourceTypes: RESOURCE_TYPES }
  }));
}

let inflight = null;

async function setBlocking(on) {
  const existing = await chrome.declarativeNetRequest.getDynamicRules();
  const removeRuleIds = existing.map((r) => r.id);
  if (removeRuleIds.length) {
    await chrome.declarativeNetRequest.updateDynamicRules({ removeRuleIds });
  }
  if (on) {
    await chrome.declarativeNetRequest.updateDynamicRules({ addRules: blockRules() });
  }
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

chrome.runtime.onInstalled.addListener(start);
chrome.runtime.onStartup.addListener(start);
chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === "siteblock-sync") sync();
});
start();
