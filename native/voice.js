// Browser version of MainActivity.kt: voice notes, dictation and narration.
(function () {
  'use strict';
  const tell = (event, value) =>
    window.plannerVoiceEvent && window.plannerVoiceEvent(event, JSON.stringify(value ?? null));
  const fail = (code) => Object.assign(new Error(code), { code });

  let recorder = null, player = null, narration = 0;

  function store(mode, action) {
    return new Promise((resolve, reject) => {
      const open = indexedDB.open('planner-voice', 1);
      open.onupgradeneeded = () => open.result.createObjectStore('notes');
      open.onerror = () => reject(fail('storage'));
      open.onsuccess = () => {
        const db = open.result;
        const tx = db.transaction('notes', mode);
        const request = action(tx.objectStore('notes'));
        tx.oncomplete = () => { db.close(); resolve(request.result); };
        tx.onabort = tx.onerror = () => { db.close(); reject(fail('storage')); };
      };
    });
  }

  function stopPlaying() {
    if (!player) return;
    player.pause();
    URL.revokeObjectURL(player.src);
    player = null;
  }

  async function record(id) {
    if (!navigator.mediaDevices || !window.MediaRecorder) throw fail('voice');
    stopPlaying();
    let stream;
    try {
      stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    } catch (e) {
      return false; // Microphone refused or missing.
    }
    const chunks = [];
    const r = new MediaRecorder(stream);
    r.ondataavailable = (e) => { if (e.data.size) chunks.push(e.data); };
    const saved = new Promise((resolve) => {
      r.onstop = async () => {
        stream.getTracks().forEach((t) => t.stop());
        try {
          if (!chunks.length) return resolve(false);
          const blob = new Blob(chunks, { type: r.mimeType });
          await store('readwrite', (s) => s.put(blob, id));
          resolve(true);
        } catch (e) {
          resolve(false);
        }
      };
    });
    r.start();
    recorder = { r, saved };
    return true;
  }

  async function stopRecording() {
    if (!recorder) return false;
    const { r, saved } = recorder;
    recorder = null;
    if (r.state !== 'inactive') r.stop();
    return saved;
  }

  async function play(id) {
    stopPlaying();
    const blob = await store('readonly', (s) => s.get(id));
    if (!blob) throw fail('voice');
    const audio = new Audio(URL.createObjectURL(blob));
    player = audio;
    audio.onended = () => {
      if (player !== audio) return;
      stopPlaying();
      tell('playbackDone');
    };
    await audio.play();
    return true;
  }

  function dictate(language) {
    const Recognition = window.SpeechRecognition || window.webkitSpeechRecognition;
    if (!Recognition) throw fail('missing');
    return new Promise((resolve, reject) => {
      const r = new Recognition();
      r.lang = language;
      r.interimResults = false;
      let words = null;
      r.onresult = (e) => { words = e.results[0][0].transcript; };
      r.onerror = (e) => {
        if (e.error === 'no-speech' || e.error === 'aborted') return;
        reject(fail('voice'));
      };
      r.onend = () => resolve(words);
      r.start();
    });
  }

  // Browsers load their voices late, so wait briefly for them.
  function voices() {
    const now = speechSynthesis.getVoices();
    if (now.length) return Promise.resolve(now);
    return new Promise((resolve) => {
      const done = () => resolve(speechSynthesis.getVoices());
      speechSynthesis.addEventListener('voiceschanged', done, { once: true });
      setTimeout(done, 1500);
    });
  }

  async function narrate({ lines, from }) {
    if (!window.speechSynthesis) throw fail('noTelugu');
    const run = ++narration;
    const voice = (await voices()).find((v) => v.lang.toLowerCase().startsWith('te'));
    if (!voice) throw fail('noTelugu');
    if (run !== narration) return false;
    speechSynthesis.cancel();
    const next = (i) => {
      if (run !== narration) return;
      if (i >= lines.length) return tell('narrationDone');
      const u = new SpeechSynthesisUtterance(lines[i]);
      u.voice = voice;
      u.lang = voice.lang;
      u.rate = 0.9;
      u.onstart = () => { if (run === narration) tell('sentence', i); };
      u.onend = () => next(i + 1);
      u.onerror = () => { if (run === narration) tell('narrationDone'); };
      narrate.current = u; // Chrome can drop an utterance nothing refers to.
      speechSynthesis.speak(u);
    };
    next(from);
    return true;
  }

  const methods = {
    record,
    stopRecording,
    play,
    dictate,
    narrate,
    stopPlaying: () => { stopPlaying(); return true; },
    delete: async (id) => {
      stopPlaying();
      await store('readwrite', (s) => s.delete(id));
      return true;
    },
    stopNarration: () => {
      narration++;
      if (window.speechSynthesis) speechSynthesis.cancel();
      return true;
    },
    installVoice: () => false,
  };

  window.plannerVoice = async (method, args) => {
    try {
      const value = await methods[method](JSON.parse(args));
      return JSON.stringify({ value: value ?? null });
    } catch (e) {
      return JSON.stringify({ error: e.code && typeof e.code === 'string' ? e.code : 'voice' });
    }
  };
})();
