import { EditorState, Compartment } from "@codemirror/state";
import {
  EditorView,
  ViewUpdate,
  keymap,
  lineNumbers,
  highlightActiveLine,
  highlightActiveLineGutter,
  highlightSpecialChars,
  drawSelection,
  dropCursor,
  rectangularSelection,
  crosshairCursor,
  hoverTooltip,
} from "@codemirror/view";
import {
  defaultKeymap,
  history,
  historyKeymap,
  indentWithTab,
} from "@codemirror/commands";
import {
  bracketMatching,
  foldGutter,
  foldKeymap,
  indentOnInput,
} from "@codemirror/language";
import { closeBrackets, closeBracketsKeymap, autocompletion, completionKeymap, snippet } from "@codemirror/autocomplete";
import { javascript } from "@codemirror/lang-javascript";
import { searchKeymap, highlightSelectionMatches } from "@codemirror/search";
import { lintGutter, linter, setDiagnostics } from "@codemirror/lint";
import { connectNativeBridge, announceReady, callNative } from "./bridge.js";
import { STUDIO_PROTOCOL_VERSION, StudioMessage } from "./studioProtocol.js";
import { scriptWidgetCompletions, useSnippets } from "./scriptWidgetCompletions.js";

useSnippets(snippet);
import { scriptWidgetDiagnostics, scriptWidgetHover } from "./scriptWidgetLanguage.js";
import { studioTheme } from "./studioTheme.js";
import { visualLayoutEditor } from "./visualLayoutEditor.js";
import { setVisualLayoutResources } from "./visualAssets.js";
import { loadDocumentState, saveDocumentState } from "./documentState.js";
import { DocumentSaveCoordinator, initialStudioState, recoverableDraft, reduceStudioState, removeDraft, shouldWarnBeforeLeaving, writeDraft } from "./webStudioState.js";
import { WebStudioAPI } from "./webStudioAPI.js";
import "./style.css";

// The Android app serves this bundle to its WebView from a private https
// origin and exposes ScriptWidgetAndroid; that is a native host, not Web Studio.
const isWebStudio = /^https?:$/.test(window.location.protocol) && !window.ScriptWidgetAndroid;
const editorParent = document.querySelector(isWebStudio ? "#editor" : "#native-editor");

const readOnly = new Compartment();
const theme = new Compartment();
let bridge = null;
let documentID = null;
let documentSessionID = null;
let documentVersion = 0;
let documentGeneration = 0;
let suppressChanges = false;
let saveTimer = null;
let stateTimer = null;
const saveStatus = document.querySelector("#save-status");
let webStudioController = null;

function setSaveStatus(value, state = "idle") {
  saveStatus.textContent = value;
  saveStatus.dataset.state = state;
}

function persistEditorState() {
  window.clearTimeout(stateTimer);
  stateTimer = window.setTimeout(() => {
    const selection = view.state.selection.main;
    saveDocumentState(window.localStorage, documentID, {
      anchor: selection.anchor,
      head: selection.head,
      scrollTop: view.scrollDOM.scrollTop,
    });
  }, 180);
}

function systemTheme() {
  return window.matchMedia?.("(prefers-color-scheme: dark)").matches ? "dark" : "light";
}

function scheduleSave() {
  window.clearTimeout(saveTimer);
  setSaveStatus("Saving…", "saving");
  saveTimer = window.setTimeout(() => {
    const content = view.state.doc.toString(), version = documentVersion, id = documentID, session = documentSessionID, generation = documentGeneration;
    callNative(bridge, StudioMessage.documentSave, { content, version }, id, (response = {}) => {
      if (isWebStudio || id !== documentID || session !== documentSessionID || generation !== documentGeneration || version !== documentVersion) return;
      setSaveStatus(response.result === "ok" || response.result === "unavailable" ? "Saved" : "Save failed", response.result === "failed" ? "error" : "saved");
    }, session);
  }, 700);
}

function onEditorUpdate(update) {
  if (update.selectionSet || update.viewportChanged || update.docChanged) persistEditorState();
  if (!update.docChanged || suppressChanges) return;
  documentVersion += 1;
  webStudioController?.documentChanged();
  const changes = [];
  update.changes.iterChanges((fromA, toA, fromB, toB, inserted) => {
    changes.push({ from: fromA, to: toA, insert: inserted.toString(), newFrom: fromB, newTo: toB });
  });
  callNative(bridge, StudioMessage.documentChanged, { changes, version: documentVersion }, documentID, undefined, documentSessionID);
  scheduleSave();
}

const extensions = [
  lineNumbers(),
  highlightActiveLineGutter(),
  highlightSpecialChars(),
  history(),
  visualLayoutEditor({ refreshResources: () => new Promise((resolve, reject) => {
    const expectedID = documentID, generation = documentGeneration, expectedSession = documentSessionID;
    const timeout = window.setTimeout(() => reject(new Error("Resource refresh timed out")), 5000);
    callNative(bridge, StudioMessage.documentResources, {}, expectedID, (response = {}) => {
      window.clearTimeout(timeout);
      if (expectedID !== documentID || generation !== documentGeneration || response.result !== "ok" || response.documentID !== expectedID || !Array.isArray(response.resources)) reject(new Error("Document resources are unavailable"));
      else resolve(response.resources);
    }, expectedSession);
  }) }),
  foldGutter(),
  drawSelection(),
  dropCursor(),
  EditorState.allowMultipleSelections.of(true),
  indentOnInput(),
  bracketMatching(),
  closeBrackets(),
  autocompletion({ override: [scriptWidgetCompletions], activateOnTyping: true }),
  rectangularSelection(),
  crosshairCursor(),
  highlightActiveLine(),
  highlightSelectionMatches(),
  lintGutter(),
  linter(scriptWidgetDiagnostics, { delay: 350 }),
  hoverTooltip(scriptWidgetHover),
  javascript({ jsx: true }),
  keymap.of([
    indentWithTab,
    ...closeBracketsKeymap,
    ...defaultKeymap,
    ...searchKeymap,
    ...historyKeymap,
    ...foldKeymap,
    ...completionKeymap,
  ]),
  readOnly.of(EditorState.readOnly.of(false)),
  theme.of(studioTheme(systemTheme())),
  EditorView.updateListener.of(onEditorUpdate),
  EditorView.contentAttributes.of({ autocapitalize: "off", autocomplete: "off", spellcheck: "false" }),
];

const view = new EditorView({
  state: EditorState.create({ doc: "", extensions }),
  parent: editorParent,
});

function replaceDocument(content, nextDocumentID = documentID, version = 0, notifyNative = false) {
  window.clearTimeout(saveTimer);
  documentGeneration += 1;
  const previousSelection = view.state.selection.main;
  saveDocumentState(window.localStorage, documentID, { anchor: previousSelection.anchor, head: previousSelection.head, scrollTop: view.scrollDOM.scrollTop });
  suppressChanges = true;
  const changedDocument = nextDocumentID !== documentID;
  documentID = nextDocumentID;
  documentVersion = version;
  const restored = loadDocumentState(window.localStorage, documentID, (content ?? "").length);
  const selection = restored ? { anchor: restored.anchor, head: restored.head } : { anchor: 0 };
  if (changedDocument) {
    // A native document.open must not make Undo restore another file's source.
    // Keep configured theme/access, but start this document's history clean.
    const appearance = theme.get(view.state), wasReadOnly = view.state.readOnly;
    let nextState = EditorState.create({ doc: content ?? "", extensions, selection });
    nextState = nextState.update({ effects: [theme.reconfigure(appearance), readOnly.reconfigure(EditorState.readOnly.of(wasReadOnly))] }).state;
    view.setState(nextState);
  } else {
    view.dispatch({ changes: { from: 0, to: view.state.doc.length, insert: content ?? "" }, selection, scrollIntoView: true });
  }
  if (restored) window.requestAnimationFrame(() => { view.scrollDOM.scrollTop = restored.scrollTop; });
  suppressChanges = false;
  if (notifyNative) callNative(bridge, StudioMessage.documentChanged, { content: view.state.doc.toString(), version: documentVersion }, documentID, undefined, documentSessionID);
  setSaveStatus("Saved", "saved");
}

function insertText(content) {
  if (view.state.readOnly) return false;
  const range = view.state.selection.main;
  view.dispatch({
    changes: { from: range.from, to: range.to, insert: content },
    selection: { anchor: range.from + content.length },
    userEvent: "input",
  });
  view.focus();
  return true;
}

async function formatDocument() {
  if (view.state.readOnly) return false;
  const source = view.state.doc.toString(), generation = documentGeneration, version = documentVersion;
  const current = () => !view.state.readOnly && generation === documentGeneration && version === documentVersion && source === view.state.doc.toString();
  try {
    const [{ format }, { default: babelPlugin }, { default: estreePlugin }] = await Promise.all([
      import("prettier/standalone"),
      import("prettier/plugins/babel"),
      import("prettier/plugins/estree"),
    ]);
    const formatted = await format(source, {
      parser: "babel",
      plugins: [babelPlugin, estreePlugin],
      semi: true,
      singleQuote: true,
      trailingComma: "es5",
    });
    if (!current()) return false;
    replaceDocument(formatted, documentID, documentVersion + 1, true);
    scheduleSave();
    return true;
  } catch (error) {
    if (current()) callNative(bridge, "diagnostics.publish", { message: String(error), severity: "error" }, documentID, undefined, documentSessionID);
    return false;
  }
}

function setReadOnly(value) {
  view.dispatch({ effects: readOnly.reconfigure(EditorState.readOnly.of(Boolean(value))) });
}

function setTheme(mode) {
  const resolved = mode === "dark" || mode === "light" ? mode : systemTheme();
  document.documentElement.dataset.theme = resolved;
  view.dispatch({ effects: theme.reconfigure(studioTheme(resolved)) });
}

function publishDiagnostics(items = []) {
  const diagnostics = items.map((item) => ({
    from: Math.max(0, Math.min(item.from ?? 0, view.state.doc.length)),
    to: Math.max(0, Math.min(item.to ?? item.from ?? 0, view.state.doc.length)),
    severity: item.severity ?? "error",
    message: item.message ?? "Unknown error",
  }));
  view.dispatch(setDiagnostics(view.state, diagnostics));
}

function register(name, handler) {
  bridge.registerHandler(name, async (data = {}, callback = () => {}) => {
    try {
      if (documentSessionID !== null && name !== StudioMessage.documentOpen && name !== StudioMessage.editorSetTheme &&
          (data.documentID !== documentID || data.sessionID !== documentSessionID)) throw new Error("The editor session changed.");
      callback({ result: "ok", ...(await handler(data)) });
    } catch (error) {
      callback({ result: "failed", message: String(error) });
    }
  });
}

connectNativeBridge((nativeBridge) => {
  bridge = nativeBridge;

  register(StudioMessage.documentOpen, ({ payload = {}, documentID: id, sessionID = null }) => {
    documentSessionID = sessionID;
    replaceDocument(payload.content, id, payload.version ?? 0);
    setVisualLayoutResources(view, payload.resources ?? []);
    setReadOnly(payload.readOnly);
    if (payload.dirty) {
      setSaveStatus("Restored unsaved edits", "editing");
      if (!payload.readOnly) scheduleSave();
    }
    return { protocolVersion: STUDIO_PROTOCOL_VERSION };
  });
  register(StudioMessage.documentReplace, ({ payload = {}, documentID: id }) => {
    if (view.state.readOnly || (payload.expectedContent !== undefined && payload.expectedContent !== view.state.doc.toString())) throw new Error("The file changed or is read only.");
    replaceDocument(payload.content, id, payload.version ?? documentVersion, true);
    return {};
  });
  register(StudioMessage.documentSetReadOnly, ({ payload = {} }) => {
    setReadOnly(payload.readOnly);
    return { readOnly: Boolean(payload.readOnly) };
  });
  register(StudioMessage.editorInsert, ({ payload = {} }) => ({ inserted: insertText(payload.content ?? "") }));
  register(StudioMessage.editorFormat, async () => ({ formatted: await formatDocument() }));
  register(StudioMessage.editorSetTheme, ({ payload = {} }) => {
    setTheme(payload.theme);
    return {};
  });
  register(StudioMessage.editorGetState, () => ({
    content: view.state.doc.toString(),
    version: documentVersion,
    documentID,
    sessionID: documentSessionID,
    selection: { from: view.state.selection.main.from, to: view.state.selection.main.to },
  }));
  register(StudioMessage.diagnosticsPublish, ({ payload = {} }) => {
    publishDiagnostics(payload.items);
    return {};
  });

  // Legacy handlers allow iOS and macOS to migrate independently.
  register("editor_setValue", ({ value }) => { replaceDocument(value); return {}; });
  register("editor_insertValue", ({ value }) => ({ inserted: insertText(value ?? "") }));
  register("editor_getValue", () => ({ value: view.state.doc.toString() }));
  register("editor_setReadonly", ({ readonly }) => { setReadOnly(readonly); return { readonly: Boolean(readonly) }; });
  register("editor_formatCode", async () => ({ formatted: await formatDocument() }));

  announceReady(bridge);
});

if (isWebStudio) {
  document.querySelector("#native-editor").hidden = true;
  document.querySelector("#web-studio").hidden = false;
  startWebStudio();
}

async function startWebStudio() {
  const dialog = document.querySelector("#pair-dialog");
  const form = document.querySelector("#pair-form");
  const errorOutput = document.querySelector("#pair-error");
  const packageSelect = document.querySelector("#package-select");
  const fileSelect = document.querySelector("#file-select");
  const connectionStatus = document.querySelector("#connection-status");
  const disconnectButton = document.querySelector("#disconnect-button");
  const grid = document.querySelector("#studio-grid");
  const editorColumn = document.querySelector(".editor-column");
  const recoveryBanner = document.querySelector("#recovery-banner");
  const conflictBanner = document.querySelector("#conflict-banner");
  const commandDialog = document.querySelector("#command-dialog");
  const commandSearch = document.querySelector("#command-search");
  const commandList = document.querySelector("#command-list");
  const compareDialog = document.querySelector("#compare-dialog");
  const previewImage = document.querySelector("#device-preview");
  const previewTarget = document.querySelector("#preview-target");
  const previewDetail = document.querySelector("#preview-detail");
  const previewStatus = document.querySelector("#status-preview");
  let token = window.sessionStorage.getItem("scriptwidget.web-studio.token") || "";
  let packages = [];
  let heartbeatTimer = null;
  let diagnosticsTimer = null;
  let eventTimer = null;
  let eventChannelGeneration = 0;
  let eventSequence = 0;
  let previewRevision = 0;
  let previewSnapshotSequence = 0;
  let previewObjectURL = null;
  let remoteRevision = "";
  let serverContent = "";
  let conflict = null;
  let studioState = initialStudioState();
  let loadedPackageID = "";
  let loadedPath = "";
  let saveCoordinator = null;

  function requirePairing(message = "Session ended. Enter the new code shown on your device.") {
    token = "";
    eventSequence = 0;
    previewRevision = 0;
    clearPreviewSnapshot();
    previewTarget.textContent = "On device";
    previewDetail.textContent = "Not requested";
    previewStatus.textContent = "Preview idle";
    window.sessionStorage.removeItem("scriptwidget.web-studio.token");
    disconnectButton.hidden = true;
    updateState({ type: "DISCONNECTED" });
    connectionStatus.textContent = message;
    setReadOnly(true);
    if (!dialog.open) dialog.showModal();
  }

  function updateState(event) {
    studioState = reduceStudioState(studioState, event);
    const labels = { connecting: "Connecting", connected: "Connected", offline: "Offline", disconnected: "Disconnected" };
    const saveLabels = { idle: "Ready", draft: "Draft saved locally", saving: "Saving…", saved: "Saved", error: "Save failed", conflict: "Conflict" };
    connectionStatus.dataset.state = studioState.connection;
    document.querySelector("#status-connection").textContent = labels[studioState.connection] || studioState.connection;
    setSaveStatus(saveLabels[studioState.save] || studioState.save, studioState.save);
    document.querySelector("#dirty-indicator").hidden = !["draft", "saving", "error", "conflict"].includes(studioState.save);
  }

  const apiClient = new WebStudioAPI({ token: () => token, onUnauthorized: () => requirePairing() });
  const api = (path, options) => apiClient.request(path, options);

  saveCoordinator = new DocumentSaveCoordinator(({ packageID, path, content, baseRevision }) => (
    api("/api/v1/document", {
      method: "PUT",
      body: JSON.stringify({ package: packageID, path, content, baseRevision }),
    })
  ));

  async function pair(code) {
    const result = await api("/api/v1/pair", { method: "POST", body: JSON.stringify({ code }) });
    token = result.token;
    window.sessionStorage.setItem("scriptwidget.web-studio.token", token);
    disconnectButton.hidden = false;
    updateState({ type: "CONNECTED" });
    startHeartbeat();
  }

  function startHeartbeat() {
    window.clearInterval(heartbeatTimer);
    heartbeatTimer = window.setInterval(async () => {
      if (!token) return;
      try {
        const session = await api("/api/v1/session");
        if (!navigator.onLine) return;
        applySession(session);
        updateState({ type: "CONNECTED" });
      } catch (error) {
        if (error.status !== 401) {
          connectionStatus.textContent = `Interrupted · ${error.message}`;
          updateState({ type: "OFFLINE" });
        }
      }
    }, 5000);
  }

  async function loadPackages() {
    const result = await api("/api/v1/packages");
    packages = result.packages || [];
    packageSelect.replaceChildren(...packages.map((item) => new Option(item.name, item.id)));
    if (!packages.length) {
      connectionStatus.textContent = "No editable widgets";
      setReadOnly(true);
      return;
    }
    await loadFiles();
  }

  async function loadFiles() {
    const selected = packages.find((item) => item.id === packageSelect.value);
    const files = selected?.files || [];
    fileSelect.replaceChildren(...files.map((path) => new Option(path, path)));
    const preferred = files.includes(selected?.entry) ? selected.entry : files[0];
    if (preferred) fileSelect.value = preferred;
    await loadDocument();
  }

  async function refreshFiles(preferredPath = "") {
    const result = await api("/api/v1/packages");
    packages = result.packages || [];
    packageSelect.replaceChildren(...packages.map((item) => new Option(item.name, item.id)));
    if (loadedPackageID) packageSelect.value = loadedPackageID;
    const selected = packages.find((item) => item.id === packageSelect.value);
    const files = selected?.files || [];
    fileSelect.replaceChildren(...files.map((path) => new Option(path, path)));
    fileSelect.value = files.includes(preferredPath) ? preferredPath : (files.includes(loadedPath) ? loadedPath : selected?.entry || files[0]);
  }

  async function loadDocument() {
    if (!packageSelect.value || !fileSelect.value) return;
    const query = new URLSearchParams({ package: packageSelect.value, path: fileSelect.value });
    const result = await api(`/api/v1/document?${query}`);
    const nextID = `${packageSelect.value}/${fileSelect.value}`;
    loadedPackageID = packageSelect.value;
    loadedPath = fileSelect.value;
    remoteRevision = result.revision;
    serverContent = result.content;
    conflict = null;
    conflictBanner.hidden = true;
    replaceDocument(result.content, nextID, 0);
    setVisualLayoutResources(view, packages.find(item => item.id === loadedPackageID)?.files ?? []);
    saveCoordinator.open({ documentID: nextID, packageID: loadedPackageID, path: loadedPath, revision: result.revision, content: result.content });
    setReadOnly(Boolean(result.readOnly));
    updateDocumentChrome(result);
    selectDevicePreview(result.preview);
    const draft = recoverableDraft(window.localStorage, nextID, result.content, result.revision);
    recoveryBanner.hidden = !draft;
    recoveryBanner._draft = draft;
    document.querySelector("#recovery-message").textContent = draft?.isStale ? "The device version also changed. Review before saving." : "Restore it or keep the device version.";
    connectionStatus.textContent = "Connected";
    updateState({ type: "CONNECTED" });
    disconnectButton.hidden = false;
    renderProblems();
    startHeartbeat();
    startEventChannel();
  }

  function updateDocumentChrome(result) {
    document.querySelector("#breadcrumb-package").textContent = result.packageName || packageSelect.value;
    document.querySelector("#breadcrumb-file").textContent = fileSelect.value;
    document.querySelector("#editor-tab-name").textContent = fileSelect.value;
    document.querySelector("#revision-detail").textContent = remoteRevision ? remoteRevision.slice(0, 8) : "—";
    document.querySelector("#access-detail").textContent = result.readOnly ? "Read only" : "Editable";
  }

  function applySession(session) {
    if (session.device) {
      document.querySelector("#device-name").textContent = session.device.name || session.device.model;
      document.querySelector("#device-system").textContent = `${session.device.model} · ${session.device.system}`;
    }
    const preview = session.preview;
    selectDevicePreview(preview);
    if (preview?.snapshotSequence) refreshPreviewSnapshot(preview.sequence, preview.snapshotSequence);
  }

  function clearPreviewSnapshot() {
    previewImage.hidden = true;
    previewImage.removeAttribute("src");
    if (previewObjectURL) URL.revokeObjectURL(previewObjectURL);
    previewObjectURL = null;
    previewSnapshotSequence = 0;
  }

  function selectDevicePreview(preview) {
    if (!Number.isSafeInteger(preview?.sequence) || preview.sequence <= previewRevision) return;
    previewRevision = preview.sequence;
    clearPreviewSnapshot();
    previewTarget.textContent = preview.package;
    previewStatus.textContent = "Preview requested";
    previewDetail.textContent = "Requested on device";
  }

  async function refreshPreviewSnapshot(revision, sequence) {
    if (revision !== previewRevision || sequence <= previewSnapshotSequence) return;
    const sessionToken = token;
    try {
      const blob = await apiClient.requestBlob(`/api/v1/preview?revision=${revision}`);
      if (token !== sessionToken || revision !== previewRevision || sequence <= previewSnapshotSequence) return;
      clearPreviewSnapshot();
      previewSnapshotSequence = sequence;
      previewObjectURL = URL.createObjectURL(blob);
      previewImage.src = previewObjectURL;
      previewImage.hidden = false;
      previewStatus.textContent = "Preview rendered";
      previewDetail.textContent = "Rendered on device";
    } catch {}
  }

  function appendConsole(payload) {
    const list = document.querySelector("#console-list");
    const item = document.createElement("li");
    item.className = payload.level || "info";
    item.textContent = payload.message || "";
    list.append(item);
    while (list.children.length > 200) list.firstChild.remove();
    list.scrollTop = list.scrollHeight;
  }

  function startEventChannel() {
    window.clearTimeout(eventTimer);
    const sessionToken = token;
    const generation = ++eventChannelGeneration;
    const isCurrent = () => token === sessionToken && generation === eventChannelGeneration;
    const poll = async () => {
      if (!sessionToken || !isCurrent()) return;
      try {
        const result = await api(`/api/v1/events?after=${eventSequence}`);
        if (!isCurrent()) return;
        eventSequence = result.nextSequence ?? eventSequence;
        for (const event of result.events || []) {
          if (event.type === "console") appendConsole(event.payload || {});
          if (event.type === "preview.requested") selectDevicePreview(event.payload);
          if (event.type === "preview.snapshot" && event.payload) {
            refreshPreviewSnapshot(event.payload.previewRevision, event.payload.sequence);
          }
          if (event.type === "files.changed" && event.payload?.package === loadedPackageID) refreshFiles(loadedPath).catch(showError);
        }
        updateState({ type: "CONNECTED" });
      } catch (error) {
        if (isCurrent() && error.status !== 401) updateState({ type: "OFFLINE" });
      } finally {
        if (isCurrent()) eventTimer = window.setTimeout(poll, 1000);
      }
    };
    poll();
  }

  function renderProblems() {
    const items = scriptWidgetDiagnostics(view);
    const list = document.querySelector("#problems-list");
    list.replaceChildren(...items.map((item) => {
      const line = view.state.doc.lineAt(item.from);
      const li = document.createElement("li");
      li.className = `problem-item ${item.severity}`;
      const button = document.createElement("button");
      button.type = "button";
      button.innerHTML = `<span class="problem-severity">${item.severity === "error" ? "●" : "▲"}</span><span></span><span class="problem-location">Ln ${line.number}</span>`;
      button.children[1].textContent = item.message;
      button.addEventListener("click", () => { view.dispatch({ selection: { anchor: item.from }, scrollIntoView: true }); view.focus(); });
      li.append(button);
      return li;
    }));
    document.querySelector("#problems-count").textContent = String(items.length);
    document.querySelector("#status-problem-count").textContent = String(items.length);
    document.querySelector("#problems-summary").textContent = items.length ? `${items.filter((x) => x.severity === "error").length} errors, ${items.filter((x) => x.severity !== "error").length} warnings` : "No problems detected";
  }

  async function saveWebDocument(content, callback, overrideRevision = null) {
    if (saveCoordinator.snapshot()?.content !== content) saveCoordinator.edit(content);
    if (overrideRevision) saveCoordinator.rebase(overrideRevision);
    updateState({ type: "SAVING" });
    try {
      const completion = await saveCoordinator.flush();
      if (completion.ignored) { callback({ result: "ok", ignored: true }); return; }
      if (completion.skipped) { updateState({ type: "SAVED" }); callback({ result: "ok", skipped: true }); return; }
      const result = completion.result || {};
      selectDevicePreview(result.preview);
      const snapshot = saveCoordinator.snapshot();
      remoteRevision = snapshot?.revision || remoteRevision;
      serverContent = snapshot?.content || content;
      removeDraft(window.localStorage, documentID);
      conflict = null;
      conflictBanner.hidden = true;
      document.querySelector("#revision-detail").textContent = remoteRevision?.slice(0, 8) || "—";
      updateState({ type: "SAVED", preview: result.preview?.state });
      callback({ result: "ok", ...result });
    } catch (error) {
      if (error.status === 409) {
        conflict = error.body;
        conflictBanner.hidden = false;
        updateState({ type: "CONFLICT", conflict });
      } else {
        updateState({ type: "SAVE_FAILED" });
      }
      callback({ result: "failed", message: error.message });
    }
  }

  bridge = {
    registerHandler() {},
    callHandler(name, envelope, callback = () => {}) {
      if (name === StudioMessage.documentSave) {
        saveWebDocument(envelope.payload.content, callback);
      } else if (name === StudioMessage.documentResources) {
        const expectedID = documentID, expectedPackage = loadedPackageID;
        api("/api/v1/packages").then(result => {
          if (expectedID !== documentID || envelope.documentID !== documentID || expectedPackage !== loadedPackageID) { callback({result:"failed"}); return; }
          callback({result:"ok",documentID:expectedID,resources:(result.packages ?? []).find(item => item.id === expectedPackage)?.files ?? []});
        }).catch(() => callback({result:"failed"}));
      } else {
        callback({ result: "ok" });
      }
    },
  };

  webStudioController = {
    documentChanged() {
      const content = view.state.doc.toString();
      saveCoordinator.edit(content);
      writeDraft(window.localStorage, documentID, content, saveCoordinator.snapshot()?.revision || remoteRevision);
      updateState({ type: "EDITED" });
      window.clearTimeout(diagnosticsTimer);
      diagnosticsTimer = window.setTimeout(renderProblems, 380);
    },
  };

  async function confirmNavigation(load, restoreSelection) {
    if (!shouldWarnBeforeLeaving(studioState.save)) { await load(); return; }
    try {
      window.clearTimeout(saveTimer);
      await saveWebDocument(view.state.doc.toString(), () => {});
      if (!saveCoordinator.isDirty && studioState.save !== "conflict") { await load(); return; }
    } catch {}
    const leave = window.confirm("This document has changes that are not saved on the device. A browser draft is available. Switch anyway?");
    if (leave) await load(); else restoreSelection();
  }

  packageSelect.addEventListener("change", () => {
    const nextPackage = packageSelect.value;
    packageSelect.value = loadedPackageID;
    confirmNavigation(async () => { packageSelect.value = nextPackage; await loadFiles(); }, () => { packageSelect.value = loadedPackageID; }).catch(showError);
  });
  fileSelect.addEventListener("change", () => {
    const nextPath = fileSelect.value;
    fileSelect.value = loadedPath;
    confirmNavigation(async () => { fileSelect.value = nextPath; await loadDocument(); }, () => { fileSelect.value = loadedPath; }).catch(showError);
  });
  function showError(error) { connectionStatus.textContent = error.message || String(error); updateState({ type: "SAVE_FAILED" }); }

  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    errorOutput.textContent = "";
    try {
      await pair(document.querySelector("#pair-code").value);
      dialog.close();
      await loadPackages();
    } catch (error) { errorOutput.textContent = error.message; }
  });

  disconnectButton.addEventListener("click", async () => {
    try { await api("/api/v1/session", { method: "DELETE" }); } catch {}
    requirePairing("Disconnected. Start a new session with the code on your device.");
  });

  document.querySelector("#new-file").addEventListener("click", async () => {
    const path = window.prompt("New package-relative text file", "source/helper.js")?.trim();
    if (!path) return;
    try {
      await api("/api/v1/document", { method: "POST", body: JSON.stringify({ package: loadedPackageID, path }) });
      await refreshFiles(path);
      await loadDocument();
    } catch (error) { showError(error); }
  });
  document.querySelector("#delete-file").addEventListener("click", async () => {
    const selected = packages.find((item) => item.id === loadedPackageID);
    if (!loadedPath || loadedPath === selected?.entry) { window.alert("The widget entry file cannot be deleted."); return; }
    if (!window.confirm(`Delete ${loadedPath}? This cannot be undone.`)) return;
    try {
      const query = new URLSearchParams({ package: loadedPackageID, path: loadedPath });
      await api(`/api/v1/document?${query}`, { method: "DELETE" });
      loadedPath = "";
      await refreshFiles();
      await loadDocument();
    } catch (error) { showError(error); }
  });
  document.querySelector("#clear-console").addEventListener("click", () => document.querySelector("#console-list").replaceChildren());

  document.querySelector("#restore-draft").addEventListener("click", () => {
    const draft = recoveryBanner._draft;
    if (!draft) return;
    replaceDocument(draft.content, draft.documentID, documentVersion + 1);
    recoveryBanner.hidden = true;
    writeDraft(window.localStorage, documentID, draft.content, remoteRevision);
    updateState({ type: "EDITED" });
    renderProblems();
  });
  document.querySelector("#discard-draft").addEventListener("click", () => { removeDraft(window.localStorage, documentID); recoveryBanner.hidden = true; });
  document.querySelector("#reload-server").addEventListener("click", () => { if (!conflict) return; removeDraft(window.localStorage, documentID); remoteRevision = conflict.currentRevision; serverContent = conflict.currentContent; replaceDocument(serverContent, documentID, documentVersion + 1); saveCoordinator.open({ documentID, packageID: loadedPackageID, path: loadedPath, revision: remoteRevision, content: serverContent }); conflict = null; conflictBanner.hidden = true; updateState({ type: "SAVED" }); renderProblems(); });
  document.querySelector("#keep-local").addEventListener("click", () => { if (conflict) saveWebDocument(view.state.doc.toString(), () => {}, conflict.currentRevision); });
  document.querySelector("#compare-conflict").addEventListener("click", () => { document.querySelector("#compare-local").textContent = view.state.doc.toString(); document.querySelector("#compare-server").textContent = conflict?.currentContent || serverContent; compareDialog.showModal(); });
  compareDialog.querySelector("button").addEventListener("click", () => compareDialog.close());

  function toggleProblems() { const collapsed = editorColumn.classList.toggle("problems-collapsed"); document.querySelector("#problems-toggle").setAttribute("aria-expanded", String(!collapsed)); }
  function togglePanel(name) { grid.classList.toggle(`show-${name}`); }
  document.querySelector("#problems-toggle").addEventListener("click", toggleProblems);
  document.querySelector("#status-problems").addEventListener("click", () => { editorColumn.classList.remove("problems-collapsed"); });
  document.querySelector("#explorer-button").addEventListener("click", () => togglePanel("explorer"));
  document.querySelector("#inspector-button").addEventListener("click", () => togglePanel("inspector"));
  document.querySelectorAll("[data-close-panel]").forEach((button) => button.addEventListener("click", () => grid.classList.remove(`show-${button.dataset.closePanel}`)));

  const commands = [
    { name: "Save Document", keys: "⌘S", run: () => { window.clearTimeout(saveTimer); saveWebDocument(view.state.doc.toString(), () => {}); } },
    { name: "Format Document", keys: "⇧⌥F", run: formatDocument },
    { name: "Toggle Problems", keys: "⌘J", run: toggleProblems },
    { name: "Toggle Explorer", keys: "⌘⇧E", run: () => togglePanel("explorer") },
    { name: "Toggle Inspector", keys: "", run: () => togglePanel("inspector") },
    { name: "Use Light Theme", keys: "", run: () => setTheme("light") },
    { name: "Use Dark Theme", keys: "", run: () => setTheme("dark") },
  ];
  function renderCommands(query = "") {
    const filtered = commands.filter((command) => command.name.toLowerCase().includes(query.toLowerCase()));
    commandList.replaceChildren(...filtered.map((command) => { const li = document.createElement("li"); const button = document.createElement("button"); button.type = "button"; button.className = "command"; const name = document.createElement("span"); name.textContent = command.name; const keys = document.createElement("kbd"); keys.textContent = command.keys; button.append(name, keys); button.addEventListener("click", () => { commandDialog.close(); command.run(); }); li.append(button); return li; }));
  }
  function openCommands() { renderCommands(); commandDialog.showModal(); commandSearch.value = ""; commandSearch.focus(); }
  document.querySelector("#command-button").addEventListener("click", openCommands);
  commandSearch.addEventListener("input", () => renderCommands(commandSearch.value));
  document.addEventListener("keydown", (event) => {
    const command = event.metaKey || event.ctrlKey;
    if (command && event.shiftKey && event.key.toLowerCase() === "p") { event.preventDefault(); openCommands(); }
    else if (command && event.key.toLowerCase() === "s") { event.preventDefault(); commands[0].run(); }
    else if (command && event.key.toLowerCase() === "j") { event.preventDefault(); toggleProblems(); }
    else if (command && event.shiftKey && event.key.toLowerCase() === "e") { event.preventDefault(); togglePanel("explorer"); }
    else if (event.shiftKey && event.altKey && event.key.toLowerCase() === "f") { event.preventDefault(); formatDocument(); }
  });

  view.dom.addEventListener("keyup", updateCursor);
  view.dom.addEventListener("mouseup", updateCursor);
  function updateCursor() { const head = view.state.selection.main.head; const line = view.state.doc.lineAt(head); document.querySelector("#cursor-position").textContent = `Ln ${line.number}, Col ${head - line.from + 1}`; }

  window.addEventListener("offline", () => {
    connectionStatus.textContent = "Computer is offline";
    updateState({ type: "OFFLINE" });
  });
  window.addEventListener("online", () => {
    if (token) api("/api/v1/session").then((session) => { applySession(session); updateState({ type: "CONNECTED" }); return loadPackages(); }).catch(showError);
  });
  window.addEventListener("beforeunload", (event) => {
    if (!shouldWarnBeforeLeaving(studioState.save)) return;
    event.preventDefault();
    event.returnValue = "";
  });

  try {
    await loadPackages();
  } catch {
    requirePairing("Pair with the code shown on your device.");
  }
}

window.matchMedia?.("(prefers-color-scheme: dark)").addEventListener("change", () => setTheme("system"));

// Browser development mode remains useful without a native bridge.
if (!window.webkit) {
  replaceDocument(`// ScriptWidget Studio\nconst widget = (\n  <VStack>\n    <Text text="Hello, ScriptWidget" />\n  </VStack>\n);\n`);
}
