/*
 * Kelivo TavernHelper compatibility shim.
 *
 * Clean-room implementation of the public TavernHelper / Mvu surface used by
 * frontend cards. Synchronous reads come from __TH_STATE__ (injected before
 * this file); writes go through the TavernBridge JavaScript channel.
 */
(function () {
  'use strict';

  var state = window.__TH_STATE__ || {};
  var pending = new Map();
  var nextId = 1;
  var listeners = new Map();
  var extensionSettings = {};

  try {
    var savedSettings = window.localStorage.getItem('__th_extension_settings');
    if (savedSettings) {
      var parsedSettings = JSON.parse(savedSettings);
      if (parsedSettings && typeof parsedSettings === 'object') {
        extensionSettings = parsedSettings;
      }
    }
  } catch (error) {
    console.warn('[Tavern] extension settings unavailable', error);
  }

  function saveExtensionSettings() {
    try {
      window.localStorage.setItem(
        '__th_extension_settings',
        JSON.stringify(extensionSettings)
      );
    } catch (error) {
      console.warn('[Tavern] failed to persist extension settings', error);
    }
  }

  function clone(value) {
    return value == null ? value : JSON.parse(JSON.stringify(value));
  }

  function call(method, args) {
    return new Promise(function (resolve, reject) {
      var id = nextId++;
      pending.set(id, { resolve: resolve, reject: reject });
      var bridge = window.TavernBridge;
      if (!bridge || !bridge.postMessage) {
        pending.delete(id);
        reject(new Error('TavernBridge unavailable'));
        return;
      }
      bridge.postMessage(JSON.stringify({ id: id, method: method, args: args || [] }));
    });
  }

  window.__thResolve = function (id, result, error) {
    var entry = pending.get(id);
    if (!entry) return;
    pending.delete(id);
    if (error != null && error !== '') {
      entry.reject(new Error(String(error)));
    } else {
      entry.resolve(result);
    }
  };

  window.__thUpdateState = function (json) {
    try {
      state = typeof json === 'string' ? JSON.parse(json) : json;
      window.__TH_STATE__ = state;
      emit('stateUpdated', state);
    } catch (error) {
      console.error('[Tavern] bad state payload', error);
    }
  };

  function emit(event, data) {
    var list = listeners.get(event);
    if (!list) return;
    list.slice().forEach(function (entry) {
      try {
        entry.callback(data);
      } catch (error) {
        console.error('[Tavern] listener error', event, error);
      }
      if (entry.once) removeListener(event, entry.callback);
    });
  }

  window.__thEmit = emit;

  // Some cards (notably option panels) write into SillyTavern's composer and
  // then call `generate()`. The panel is a single document, so provide the
  // two nodes those scripts look up and forward the send through the bridge.
  function sendComposerMessage() {
    var textarea = document.getElementById('send_textarea');
    var text = textarea ? String(textarea.value || '').trim() : '';
    if (!text) return Promise.reject(new Error('Nothing to send'));
    return call('composer.send', [text]);
  }

  function installComposerBridge() {
    if (!document.body) return;
    if (!document.getElementById('send_textarea')) {
      var textarea = document.createElement('textarea');
      textarea.id = 'send_textarea';
      textarea.setAttribute('aria-hidden', 'true');
      textarea.tabIndex = -1;
      textarea.style.cssText = 'display:none';
      document.body.appendChild(textarea);
    }
    if (!document.getElementById('send_but')) {
      var button = document.createElement('button');
      button.id = 'send_but';
      button.type = 'button';
      button.style.cssText = 'display:none';
      button.addEventListener('click', function () {
        sendComposerMessage().catch(function (error) {
          console.error('[Tavern] send failed', error);
        });
      });
      document.body.appendChild(button);
    }
    var existing = document.getElementById('send_textarea');
    if (existing && !existing.__kelivoFillBound) {
      existing.__kelivoFillBound = true;
      var mirror = function () {
        call('composer.fill', [String(existing.value || '')]).catch(function () {});
      };
      existing.addEventListener('input', mirror);
      existing.addEventListener('change', mirror);
    }
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', installComposerBridge);
  } else {
    installComposerBridge();
  }

  function eventOn(event, callback) {
    if (typeof callback !== 'function') return;
    var list = listeners.get(event);
    if (!list) {
      list = [];
      listeners.set(event, list);
    }
    list.push({ callback: callback, once: false });
  }

  function eventOnce(event, callback) {
    if (typeof callback !== 'function') return;
    var list = listeners.get(event);
    if (!list) {
      list = [];
      listeners.set(event, list);
    }
    list.push({ callback: callback, once: true });
  }

  function removeListener(event, callback) {
    var list = listeners.get(event);
    if (!list) return;
    listeners.set(
      event,
      list.filter(function (entry) {
        return entry.callback !== callback;
      }),
    );
  }

  function floors() {
    return Array.isArray(state.floors) ? state.floors : [];
  }

  function lastIndex() {
    return floors().length - 1;
  }

  function variablesFor(options) {
    var opts = options || {};
    var type = opts.type || 'message';
    if (type === 'message') {
      var index = opts.message_id;
      if (index == null || index === '') index = lastIndex();
      var floor = floors()[index];
      if (floor && floor.data && Object.keys(floor.data).length > 0) {
        return clone(floor.data);
      }
      var messageVars = state.variables && state.variables.message;
      return clone(messageVars || {});
    }
    var map = (state.variables || {})[type];
    return clone(map || {});
  }

  function pathParts(path) {
    return String(path)
      .replace(/\[(\d+)\]/g, '.$1')
      .split('.')
      .filter(function (part) {
        return part !== '';
      });
  }

  function deletePath(target, path) {
    var parts = pathParts(path);
    var node = target;
    for (var i = 0; i < parts.length - 1; i++) {
      if (node == null) return;
      node = node[parts[i]];
    }
    if (node == null) return;
    delete node[parts[parts.length - 1]];
  }

  function setPath(target, path, value) {
    var parts = pathParts(path);
    var node = target;
    for (var i = 0; i < parts.length - 1; i++) {
      var key = parts[i];
      if (node[key] == null || typeof node[key] !== 'object') {
        node[key] = /^\d+$/.test(parts[i + 1]) ? [] : {};
      }
      node = node[key];
    }
    node[parts[parts.length - 1]] = value;
  }

  function deepMerge(base, extra) {
    var out = base && typeof base === 'object' ? base : {};
    Object.keys(extra || {}).forEach(function (key) {
      var value = extra[key];
      if (value && typeof value === 'object' && !Array.isArray(value)) {
        out[key] = deepMerge(out[key] && typeof out[key] === 'object' ? out[key] : {}, value);
      } else {
        out[key] = clone(value);
      }
    });
    return out;
  }

  function getVariables(options) {
    return variablesFor(options);
  }

  function replaceVariables(variables, options) {
    var next = variables && typeof variables === 'object' ? variables : {};
    return call('variables.replace', [next, options || {}]);
  }

  function updateVariablesWith(updater, options) {
    var current = getVariables(options);
    var result = typeof updater === 'function' ? updater(current) : updater;
    return Promise.resolve(result).then(function (next) {
      return replaceVariables(next == null ? current : next, options);
    });
  }

  function insertOrAssignVariables(variables, options) {
    var merged = deepMerge(getVariables(options), variables || {});
    return replaceVariables(merged, options);
  }

  function insertVariables(variables, options) {
    var current = getVariables(options);
    Object.keys(variables || {}).forEach(function (key) {
      if (!(key in current)) current[key] = clone(variables[key]);
    });
    return replaceVariables(current, options);
  }

  function deleteVariable(path, options) {
    var current = getVariables(options);
    deletePath(current, path);
    return replaceVariables(current, options);
  }

  function resolveRange(range, end) {
    var raw = range == null ? '' : String(range).trim();
    if (raw === '') return [0, end];
    raw = raw.replace(/\{\{lastMessageId\}\}/g, String(end));
    function toIndex(token) {
      var value = parseInt(token, 10);
      if (isNaN(value)) return null;
      return value < 0 ? end + 1 + value : value;
    }
    var dash = raw.indexOf('-', 1);
    if (dash > 0) {
      var start = toIndex(raw.slice(0, dash));
      var stop = toIndex(raw.slice(dash + 1));
      if (start == null || stop == null) return null;
      return [start, stop];
    }
    var single = toIndex(raw);
    return single == null ? null : [single, single];
  }

  function getChatMessages(range, options) {
    var opts = options || {};
    var all = floors();
    var bounds = resolveRange(range, all.length - 1);
    if (!bounds) return [];
    var from = Math.max(0, bounds[0]);
    var to = Math.min(all.length - 1, bounds[1]);
    var result = [];
    for (var index = from; index <= to; index++) {
      var floor = all[index];
      if (!floor) continue;
      if (opts.role && opts.role !== 'all' && floor.role !== opts.role) continue;
      if (
        opts.hide_state &&
        opts.hide_state !== 'all' &&
        ((opts.hide_state === 'hidden') !== !!floor.is_hidden)
      ) {
        continue;
      }
      var item = clone(floor);
      if (!opts.include_swipes) {
        delete item.swipes;
        delete item.swipes_data;
        delete item.swipes_info;
      }
      result.push(item);
    }
    return result;
  }

  function getLastMessageId() {
    return lastIndex();
  }

  function getCurrentMessageId() {
    var all = floors();
    for (var index = all.length - 1; index >= 0; index--) {
      if (all[index].role === 'assistant') return index;
    }
    return lastIndex();
  }

  function substitudeMacros(text) {
    var macros = state.macros || {};
    return String(text == null ? '' : text).replace(/\{\{\s*([^}]+?)\s*\}\}/g, function (match, name) {
      var key = name.toLowerCase();
      if (key === 'user' || key === 'username') return state.userName || '';
      if (key === 'char' || key === 'charname') return state.characterName || '';
      if (key === 'lastmessageid') return String(lastIndex());
      if (key === 'currentmessageid') return String(getCurrentMessageId());
      if (Object.prototype.hasOwnProperty.call(macros, key)) return String(macros[key]);
      return match;
    });
  }

  function setChatMessages(messages, options) {
    return call('chat.setMessages', [messages || [], options || {}]);
  }

  function createChatMessages(messages, options) {
    return call('chat.createMessages', [messages || [], options || {}]);
  }

  function deleteChatMessages(ids, options) {
    return call('chat.deleteMessages', [ids || [], options || {}]);
  }

  function triggerSlash(command) {
    return call('slash.trigger', [String(command == null ? '' : command)]);
  }

  function injectPrompts(prompts, options) {
    return call('prompts.inject', [prompts || [], options || {}]);
  }

  function uninjectPrompts(ids) {
    return call('prompts.uninject', [ids || []]);
  }

  function getWorldbookNames() {
    return call('worldbook.getNames', []);
  }

  function getWorldbook(name) {
    return call('worldbook.get', [String(name == null ? '' : name)]);
  }

  function replaceWorldbook(name, entries) {
    return call('worldbook.replace', [String(name == null ? '' : name), entries || []]);
  }

  function createWorldbookEntries(name, entries) {
    return call('worldbook.createEntries', [String(name == null ? '' : name), entries || []]);
  }

  function deleteWorldbookEntries(name, uids) {
    return call('worldbook.deleteEntries', [String(name == null ? '' : name), uids || []]);
  }

  function getCharWorldbookNames() {
    return call('worldbook.getCharNames', []);
  }

  function rebindCharWorldbooks(names) {
    return call('worldbook.rebindChar', [Array.isArray(names) ? names : []]);
  }

  function generateRaw(config) {
    return call('generate.raw', [config && typeof config === 'object' ? config : { user_input: String(config || '') }]);
  }

  function initializeGlobal(name, value) {
    window[name] = value;
  }

  function waitGlobalInitialized(name, timeout) {
    var limit = timeout == null ? 10000 : timeout;
    return new Promise(function (resolve, reject) {
      var start = Date.now();
      (function poll() {
        if (window[name] !== undefined) {
          resolve(window[name]);
          return;
        }
        if (Date.now() - start > limit) {
          reject(new Error('global not initialized: ' + name));
          return;
        }
        setTimeout(poll, 20);
      })();
    });
  }

  function errorCatched(fn) {
    return function () {
      try {
        return fn.apply(this, arguments);
      } catch (error) {
        console.error('[Tavern] caught error', error);
        return undefined;
      }
    };
  }

  var TavernHelper = {
    getVariables: getVariables,
    replaceVariables: replaceVariables,
    updateVariablesWith: updateVariablesWith,
    insertOrAssignVariables: insertOrAssignVariables,
    insertVariables: insertVariables,
    deleteVariable: deleteVariable,
    getChatMessages: getChatMessages,
    setChatMessages: setChatMessages,
    createChatMessages: createChatMessages,
    deleteChatMessages: deleteChatMessages,
    getLastMessageId: getLastMessageId,
    getCurrentMessageId: getCurrentMessageId,
    getCurrentCharacterName: function () {
      return state.characterName || '';
    },
    getCurrentCharacterId: function () {
      return state.characterId || '';
    },
    getCharacterNames: function () {
      return state.characterName ? [state.characterName] : [];
    },
    substitudeMacros: substitudeMacros,
    formatAsDisplayedMessage: function (text) {
      return String(text == null ? '' : text);
    },
    eventOn: eventOn,
    eventOnce: eventOnce,
    eventEmit: emit,
    eventRemoveListener: removeListener,
    eventRemoveAllListeners: function (event) {
      if (event == null) listeners.clear();
      else listeners.delete(event);
    },
    triggerSlash: triggerSlash,
    injectPrompts: injectPrompts,
    uninjectPrompts: uninjectPrompts,
    getWorldbookNames: getWorldbookNames,
    getWorldbook: getWorldbook,
    replaceWorldbook: replaceWorldbook,
    createWorldbookEntries: createWorldbookEntries,
    deleteWorldbookEntries: deleteWorldbookEntries,
    getLorebookEntries: getWorldbook,
    replaceLorebookEntries: replaceWorldbook,
    createLorebookEntries: createWorldbookEntries,
    deleteLorebookEntries: deleteWorldbookEntries,
    getCharWorldbookNames: getCharWorldbookNames,
    getCharLorebooks: getCharWorldbookNames,
    rebindCharWorldbooks: rebindCharWorldbooks,
    setCurrentCharLorebooks: rebindCharWorldbooks,
    generateRaw: generateRaw,
    initializeGlobal: initializeGlobal,
    waitGlobalInitialized: waitGlobalInitialized,
    getScriptId: function () {
      return 'kelivo-tavern-card';
    },
    getButtonEvent: function () {
      return 'card';
    },
    errorCatched: errorCatched,
  };

  window.TavernHelper = TavernHelper;

  window.getVariables = getVariables;
  window.replaceVariables = replaceVariables;
  window.updateVariablesWith = updateVariablesWith;
  window.insertOrAssignVariables = insertOrAssignVariables;
  window.insertVariables = insertVariables;
  window.deleteVariable = deleteVariable;
  window.getChatMessages = getChatMessages;
  window.setChatMessages = setChatMessages;
  window.createChatMessages = createChatMessages;
  window.deleteChatMessages = deleteChatMessages;
  window.getLastMessageId = getLastMessageId;
  window.getCurrentMessageId = getCurrentMessageId;
  window.getCurrentCharacterName = TavernHelper.getCurrentCharacterName;
  window.getCurrentCharacterId = TavernHelper.getCurrentCharacterId;
  window.getCharacterNames = TavernHelper.getCharacterNames;
  window.substitudeMacros = substitudeMacros;
  window.formatAsDisplayedMessage = TavernHelper.formatAsDisplayedMessage;
  window.eventOn = eventOn;
  window.eventOnce = eventOnce;
  window.eventEmit = emit;
  window.eventRemoveListener = removeListener;
  window.triggerSlash = triggerSlash;
  window.injectPrompts = injectPrompts;
  window.uninjectPrompts = uninjectPrompts;
  window.getWorldbookNames = getWorldbookNames;
  window.getWorldbook = getWorldbook;
  window.replaceWorldbook = replaceWorldbook;
  window.createWorldbookEntries = createWorldbookEntries;
  window.deleteWorldbookEntries = deleteWorldbookEntries;
  window.getLorebookEntries = getWorldbook;
  window.replaceLorebookEntries = replaceWorldbook;
  window.createLorebookEntries = createWorldbookEntries;
  window.deleteLorebookEntries = deleteWorldbookEntries;
  window.getCharWorldbookNames = getCharWorldbookNames;
  window.getCharLorebooks = getCharWorldbookNames;
  window.rebindCharWorldbooks = rebindCharWorldbooks;
  window.setCurrentCharLorebooks = rebindCharWorldbooks;
  window.generateRaw = generateRaw;
  window.initializeGlobal = initializeGlobal;
  window.waitGlobalInitialized = waitGlobalInitialized;
  window.getScriptId = TavernHelper.getScriptId;
  window.getButtonEvent = TavernHelper.getButtonEvent;
  window.errorCatched = errorCatched;

  window.Mvu = {
    getMvuData: function (options) {
      return getVariables(Object.assign({ type: 'message' }, options || {}));
    },
    replaceMvuData: function (data, options) {
      return call('mvu.replace', [data || {}, options || {}]);
    },
    parseMessage: function (message, oldData) {
      return call('mvu.parse', [String(message == null ? '' : message), oldData || null]);
    },
    isDuringExtraAnalysis: function () {
      return false;
    },
    events: {
      VARIABLE_INITIALIZED: 'mag_variable_initiailized',
      VARIABLE_UPDATE_STARTED: 'mag_variable_update_started',
      COMMAND_PARSED: 'mag_command_parsed',
      VARIABLE_UPDATE_ENDED: 'mag_variable_update_ended',
    },
  };

  window.SillyTavern = {
    getContext: function () {
      return {
        name1: state.userName || '',
        name2: state.characterName || '',
        chat: floors(),
        chatId: state.chatId || state.conversationId || '',
        getCurrentChatId: function () {
          return state.chatId || state.conversationId || '';
        },
        characters: state.characterName
          ? [{ name: state.characterName, avatar: '', description: '' }]
          : [],
        characterId: 0,
        this_chid: 0,
        chatMetadata: {},
        extensionSettings: extensionSettings,
        generate: sendComposerMessage,
        substituteParams: substitudeMacros,
        eventSource: {
          on: eventOn,
          once: eventOnce,
          removeListener: removeListener,
          emit: emit,
        },
        saveChat: function () {
          return Promise.resolve();
        },
        saveSettingsDebounced: saveExtensionSettings,
      };
    },
  };

  if (!window.z && window.Zod) window.z = window.Zod;

  window.__thReady = true;
  emit('tavern_ready', state);
})();