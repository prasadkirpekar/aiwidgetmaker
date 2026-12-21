(function () {
  'use strict';

  var STORAGE_KEY = 'aiwidgetmaker_app_v6';
  var mediaQuery = window.matchMedia ? window.matchMedia('(prefers-color-scheme: dark)') : null;

  var PACKS = [
    { id: 'pack-300', credits: 300, price: '$2.99', label: 'Standard pack', badge: '' },
    { id: 'pack-1200', credits: 1200, price: '$9.99', label: 'Best value for creators', badge: 'Most Popular' },
    { id: 'pack-4000', credits: 4000, price: '$24.99', label: 'Power user bundle', badge: '' }
  ];

  var GALLERY_TEMPLATES = [
    {
      id: 'tpl-github',
      title: 'GitHub PRs & CI Status',
      category: 'Developer',
      kind: 'local',
      costLabel: 'API Token · 0 credits',
      theme: 'adaptive',
      sourceLabel: 'GitHub PAT',
      subtitle: 'Live repository pull requests & build checks.',
      previewKind: 'github',
      widgetSpec: {
        kind: 'github',
        title: 'GitHub PRs & CI',
        theme: 'adaptive',
        refreshMode: 'local',
        sources: ['GitHub PAT'],
        externalDomain: 'api.github.com',
        onHomeScreen: false,
        fontScale: 'normal',
        showProgress: true,
        confirmWrites: true,
        locationEnabled: false,
        pauseInactive7d: true,
        cadence: 'Auto (iOS)',
        data: {
          repo: 'aiwidgetmaker/ios-app',
          openCount: 3,
          prs: ['#412 Fix WidgetKit timeline', '#415 Keychain BYOK sync', '#418 Daylight HIG tokens']
        }
      }
    },
    {
      id: 'tpl-mcp-ops',
      title: 'Remote MCP Ops Feed',
      category: 'Developer',
      kind: 'ai',
      costLabel: 'Remote MCP · 1 cr/refresh',
      theme: 'cobalt',
      sourceLabel: 'mcp.myserver.dev/mcp',
      subtitle: 'Reads 4 read-only MCP tools over Stateless Streamable HTTP.',
      previewKind: 'mcp',
      widgetSpec: {
        kind: 'custom',
        title: 'MCP Ops Feed',
        theme: 'cobalt',
        refreshMode: 'ai',
        sources: ['Remote MCP'],
        externalDomain: 'mcp.myserver.dev',
        onHomeScreen: false,
        fontScale: 'normal',
        showProgress: true,
        confirmWrites: true,
        locationEnabled: false,
        pauseInactive7d: true,
        cadence: 'Auto (iOS)',
        data: {
          kicker: 'mcp.myserver.dev/mcp · 4 tools',
          headline: 'Prod healthy · 2 PRs awaiting review',
          bullets: ['get_deploy_status: v26.2 green', 'get_repo_prs: #412 & #415 open', 'query_notion_db: Q1 spec synced']
        }
      }
    },
    {
      id: 'tpl-water',
      title: 'Water Tracker',
      category: 'Calendar & Health',
      kind: 'local',
      costLabel: 'Free · Local · 0 cr',
      theme: 'adaptive',
      sourceLabel: 'Local',
      subtitle: 'Interactive one-tap hydration goal tracker.',
      previewKind: 'water',
      widgetSpec: {
        kind: 'water',
        title: 'Water Tracker',
        theme: 'adaptive',
        refreshMode: 'local',
        sources: ['Local'],
        externalDomain: 'None (On-device)',
        onHomeScreen: true,
        fontScale: 'normal',
        showProgress: true,
        confirmWrites: true,
        locationEnabled: false,
        pauseInactive7d: false,
        cadence: 'Instant (Tap)',
        data: { cups: 6, goal: 8 }
      }
    },
    {
      id: 'tpl-pickleball',
      title: 'Pickleball Scoreboard',
      category: 'Free · Local',
      kind: 'local',
      costLabel: 'Free · Local · 0 cr',
      theme: 'lime',
      sourceLabel: 'Local',
      subtitle: 'Tap-to-score split-flap wins & losses with Undo.',
      previewKind: 'pickleball',
      widgetSpec: {
        kind: 'pickleball',
        title: 'Pickleball Scoreboard',
        theme: 'lime',
        refreshMode: 'local',
        sources: ['Local'],
        externalDomain: 'None (On-device)',
        onHomeScreen: true,
        fontScale: 'normal',
        showProgress: true,
        confirmWrites: true,
        locationEnabled: false,
        pauseInactive7d: false,
        cadence: 'Instant (Tap)',
        data: { wins: 4, losses: 2, history: [] }
      }
    },
    {
      id: 'tpl-meeting',
      title: 'Next Calendar Meeting',
      category: 'Calendar & Health',
      kind: 'local',
      costLabel: 'Free · Local · EventKit',
      theme: 'cobalt',
      sourceLabel: 'EventKit',
      subtitle: 'EventKit countdown & one-tap join link.',
      previewKind: 'meeting',
      widgetSpec: {
        kind: 'meeting',
        title: 'Meeting Prep',
        theme: 'cobalt',
        refreshMode: 'ai',
        sources: ['Calendar'],
        externalDomain: 'meet.google.com',
        onHomeScreen: true,
        fontScale: 'normal',
        showProgress: true,
        confirmWrites: true,
        locationEnabled: false,
        pauseInactive7d: true,
        cadence: 'Auto (iOS)',
        data: {
          inMinutes: 'In 24m',
          meetingTitle: 'Budget review',
          bullets: ['Bring Q1 numbers', 'Decide team offsite', 'Cedar + video']
        }
      }
    },
    {
      id: 'tpl-health',
      title: 'Health Steps & Rings',
      category: 'Calendar & Health',
      kind: 'local',
      costLabel: 'Free · Local · HealthKit',
      theme: 'adaptive',
      sourceLabel: 'HealthKit',
      subtitle: 'Daily movement & active energy · updates while iPhone is unlocked (cached while locked).',
      previewKind: 'health',
      widgetSpec: {
        kind: 'custom',
        title: 'Health Steps & Rings',
        theme: 'adaptive',
        refreshMode: 'local',
        sources: ['HealthKit'],
        externalDomain: 'None (HealthKit)',
        onHomeScreen: false,
        fontScale: 'normal',
        showProgress: true,
        confirmWrites: true,
        locationEnabled: false,
        pauseInactive7d: false,
        cadence: 'When Unlocked',
        data: {
          kicker: 'HealthKit · Today',
          headline: '8,420 steps · 480 kcal',
          bullets: ['84% of 10,000 step goal', '42 / 30 exercise min', 'Stand goal 10/12 hrs']
        }
      }
    },
    {
      id: 'tpl-launch',
      title: 'Launch Countdown',
      category: 'Productivity',
      kind: 'local',
      costLabel: 'Free · Local · 0 cr',
      theme: 'berry',
      sourceLabel: 'Local',
      subtitle: 'Dot-matrix countdown & interactive launch checklist.',
      previewKind: 'launch',
      widgetSpec: {
        kind: 'launch',
        title: 'Launch Countdown',
        theme: 'berry',
        refreshMode: 'local',
        sources: ['Local'],
        externalDomain: 'None (On-device)',
        onHomeScreen: true,
        fontScale: 'normal',
        showProgress: true,
        confirmWrites: true,
        locationEnabled: false,
        pauseInactive7d: false,
        cadence: 'On Task Tap',
        data: {
          dateLabel: 'Thu, Jan 14',
          headline: 'Launch in 31 days',
          tasks: [
            { label: 'QA', done: true },
            { label: 'Pricing page', done: false },
            { label: 'Press kit', done: false }
          ]
        }
      }
    },
    {
      id: 'tpl-weather',
      title: 'Run Window Forecast',
      category: 'Calendar & Health',
      kind: 'local',
      costLabel: 'Free · Local · Open-Meteo',
      theme: 'cobalt',
      sourceLabel: 'Open-Meteo',
      subtitle: 'Best dry hour today using free Open-Meteo + rounded ~1 km location.',
      previewKind: 'weather',
      widgetSpec: {
        kind: 'custom',
        title: 'Run Window',
        theme: 'cobalt',
        refreshMode: 'local',
        sources: ['Open-Meteo'],
        externalDomain: 'api.open-meteo.com',
        onHomeScreen: false,
        fontScale: 'normal',
        showProgress: true,
        confirmWrites: true,
        locationEnabled: true,
        pauseInactive7d: false,
        cadence: 'Hourly',
        data: {
          kicker: '64°F · Clear',
          headline: 'Best run: 5:30 PM',
          bullets: ['Wind 6 mph NW', 'UV index Low (2)', 'Sunset at 7:18 PM']
        }
      }
    }
  ];

  function createDefaultState() {
    return {
      appearance: 'system',
      onboarded: false,
      activeView: 'studio',
      sidebarOpen: false,
      sidebarSearch: '',
      navStack: [],
      activeSheet: null,
      mode: 'credits',
      credits: 50,
      selectedPackId: 'pack-1200',
      onboarding: {
        step: 0,
        heroIdx: 0,
        demoCups: 6,
        demoTaskDone: false,
        triedInteractive: false,
        vibe: 'meetings'
      },
      dailyCallsUsed: 4,
      dailyCallCap: 20,
      aiConsentAccepted: false,
      widgetsFilter: 'all',
      galleryFilter: 'all',
      gallerySearch: '',
      ledgerFilter: 'all',
      galleryWaterDemo: 6,
      galleryPickleWins: 4,
      galleryPickleLosses: 2,
      studio: {
        messages: [],
        draftWidgetId: null,
        size: 'medium',
        surface: 'default',
        prompt: '',
        generating: false,
        genStep: 0,
        pendingEscalation: null
      },
      widgetChats: {},
      addToHome: {
        size: 'medium',
        surface: 'default'
      },
      homePreview: {
        surface: 'default',
        selectedWidgetId: 'w-meeting',
        pickerOpen: false
      },
      widgets: [
        {
          id: 'w-meeting',
          kind: 'meeting',
          title: 'Meeting Prep',
          theme: 'cobalt',
          refreshMode: 'ai',
          sources: ['Apple Calendar (EventKit)'],
          externalDomain: 'meet.google.com',
          onHomeScreen: true,
          fontScale: 'normal',
          showProgress: true,
          confirmWrites: true,
          locationEnabled: false,
          pauseInactive7d: true,
          cadence: 'Auto (iOS)',
          data: {
            inMinutes: 'In 24m',
            meetingTitle: 'Budget review',
            bullets: ['Bring Q1 numbers', 'Decide team offsite', 'Cedar + video']
          }
        },
        {
          id: 'w-launch',
          kind: 'launch',
          title: 'Launch Countdown',
          theme: 'berry',
          refreshMode: 'local',
          sources: ['Local Storage', 'AppIntent Buttons'],
          externalDomain: 'None (On-device)',
          onHomeScreen: true,
          fontScale: 'normal',
          showProgress: true,
          confirmWrites: true,
          locationEnabled: false,
          pauseInactive7d: false,
          cadence: 'Instant (Tap)',
          data: {
            dateLabel: 'Thu, Jan 14',
            headline: 'Launch in 31 days',
            tasks: [
              { label: 'QA', done: true },
              { label: 'Pricing page', done: false },
              { label: 'Press kit', done: false }
            ]
          }
        },
        {
          id: 'w-pickleball',
          kind: 'pickleball',
          title: 'Pickleball Scoreboard',
          theme: 'lime',
          refreshMode: 'local',
          sources: ['Local Storage'],
          externalDomain: 'None (On-device)',
          onHomeScreen: true,
          fontScale: 'normal',
          showProgress: true,
          confirmWrites: true,
          locationEnabled: false,
          pauseInactive7d: false,
          cadence: 'Instant (Tap)',
          data: {
            wins: 4,
            losses: 2,
            history: []
          }
        },
        {
          id: 'w-water',
          kind: 'water',
          title: 'Water Tracker',
          theme: 'adaptive',
          refreshMode: 'local',
          sources: ['Local Storage'],
          externalDomain: 'None (On-device)',
          onHomeScreen: true,
          fontScale: 'normal',
          showProgress: true,
          confirmWrites: true,
          locationEnabled: false,
          pauseInactive7d: false,
          cadence: 'Instant (Tap)',
          data: {
            cups: 6,
            goal: 8
          }
        }
      ],
      providers: [
        {
          id: 'anthropic',
          name: 'Anthropic',
          connected: true,
          apiKey: 'sk-ant-••••9a4f',
          builderModel: 'Claude Sonnet 4.6',
          refreshModel: 'Claude Fast',
          builderOptions: ['Claude Sonnet 4.6', 'Claude Opus 4.6'],
          refreshOptions: ['Claude Fast', 'Gemini Flash (Cross-Provider)'],
          endpoint: 'https://api.anthropic.com/v1',
          lastTested: 'Connected · 240ms latency',
          keyError: ''
        },
        {
          id: 'gemini',
          name: 'Google Gemini',
          connected: true,
          apiKey: 'AIza••••7k2Q',
          builderModel: 'Gemini 3 Pro',
          refreshModel: 'Gemini 3 Flash',
          builderOptions: ['Gemini 3 Pro', 'Gemini 3.1 Pro'],
          refreshOptions: ['Gemini 3 Flash', 'Gemini 3 Flash-Lite'],
          endpoint: 'https://generativelanguage.googleapis.com/v1beta',
          lastTested: 'Connected · 190ms latency',
          keyError: ''
        },
        {
          id: 'openai',
          name: 'OpenAI',
          connected: false,
          apiKey: '',
          builderModel: 'GPT-5.4',
          refreshModel: 'GPT-5.4 mini',
          builderOptions: ['GPT-5.4', 'GPT-5.3'],
          refreshOptions: ['GPT-5.4 mini', 'GPT-5.4 nano'],
          endpoint: 'https://api.openai.com/v1',
          lastTested: '',
          keyError: ''
        },
        {
          id: 'custom',
          name: 'Custom / OpenRouter / Ollama',
          connected: false,
          apiKey: '',
          builderModel: 'qwen3-coder:32b',
          refreshModel: 'llama3.2:latest',
          builderOptions: ['qwen3-coder:32b', 'openrouter/auto'],
          refreshOptions: ['llama3.2:latest', 'openrouter/free'],
          endpoint: 'https://ollama.your-tailnet.ts.net/v1',
          lastTested: '',
          keyError: ''
        }
      ],
      nativeSources: [
        { id: 'ns-cal', name: 'Apple Calendar & Reminders', tech: 'EventKit · Read-Only', enabled: true, badge: 'Connected' },
        { id: 'ns-health', name: 'Apple Health', tech: 'HealthKit · Refreshes while unlocked', enabled: false, badge: 'Off' },
        { id: 'ns-loc', name: 'Location Services', tech: 'Rounded (~1 km) · Local Weather Only', enabled: false, badge: 'Off' },
        { id: 'ns-weather', name: 'Open-Meteo Weather', tech: 'Free · No Key · Hourly forecast', enabled: true, badge: 'Connected' }
      ],
      tokenSources: [
        { id: 'ts-github', name: 'GitHub PAT', detail: 'ghp_••••8x3m · Read-only', endpoint: 'https://api.github.com/repos/...', authHeader: 'Authorization: Bearer', readOnly: true, enabled: true },
        { id: 'ts-notion', name: 'Notion Integration', detail: 'ntn_••••4c9a · Read-write', endpoint: 'https://api.notion.com/v1/databases/...', authHeader: 'Authorization: Bearer', readOnly: false, enabled: true }
      ],
      remoteEndpoints: [
        {
          id: 'ep-mcp-1',
          kind: 'Remote MCP',
          name: 'My Dev Remote MCP',
          url: 'https://mcp.myserver.dev/mcp',
          authHeader: 'Authorization: Bearer',
          tokenMask: 'mcp_••••7d2k',
          readOnly: true,
          enabled: true,
          tools: ['list_calendar_events', 'get_repo_prs', 'query_notion_db', 'get_deploy_status'],
          expanded: false,
          testStatus: '200 OK · Streamable HTTP connected · 4 read-only tools (165ms)'
        }
      ],
      ledger: [
        { id: 'l-1', type: 'grant', title: '+50 Free Starter Credits', meta: 'Install · Welcome Bonus', delta: 50 },
        { id: 'l-2', type: 'build', title: 'Created Launch Countdown', meta: 'Widget generation · Studio', delta: -5 },
        { id: 'l-3', type: 'refresh', title: 'Meeting Prep Refreshes', meta: 'Cloud execution · 3 calls', delta: -3 },
        { id: 'l-4', type: 'ask', title: 'Ask AI Question', meta: 'Prompt assist · Gemini Flash', delta: -1 }
      ],
      askHistory: {
        'w-meeting': [
          {
            role: 'ai',
            text: 'AI Recommendation:\n1. Q1 SaaS gross margin sheet\n2. Hiring headcount delta\n3. Offsite venue quotes'
          }
        ]
      },
      pendingPromptAction: null,
      showKeyPlain: false,
      addSourceForm: {
        kind: 'API Token',
        label: 'Team GitHub Issues',
        url: 'https://api.github.com/repos/...',
        authHeader: 'Authorization: Bearer',
        token: 'ghp_••••••••8x3m',
        readOnly: true,
        testResult: '200 OK · JSON parsed (14 items · 180ms)'
      }
    };
  }

  function loadState() {
    var def = createDefaultState();
    try {
      var raw = localStorage.getItem(STORAGE_KEY);
      if (!raw) {
        var oldRaw = localStorage.getItem('aiwidgetmaker_app_v5') ||
          localStorage.getItem('aiwidgetmaker_app_v4') ||
          localStorage.getItem('aiwidgetmaker_app_v3') ||
          localStorage.getItem('aiwidgetmaker_app_v2') ||
          localStorage.getItem('aiwidgetmaker_app_v1');
        if (oldRaw) {
          var oldParsed = JSON.parse(oldRaw);
          if (oldParsed && oldParsed.appearance) {
            def.appearance = oldParsed.appearance;
          }
          if (oldParsed && typeof oldParsed.onboarded === 'boolean') {
            def.onboarded = oldParsed.onboarded;
          }
        }
        return def;
      }
      var parsed = JSON.parse(raw);
      return Object.assign({}, def, parsed, {
        sidebarOpen: false,
        onboarding: Object.assign({}, def.onboarding, (parsed && parsed.onboarding) || {}),
        studio: Object.assign({}, def.studio, (parsed && parsed.studio) || {}),
        widgetChats: Object.assign({}, def.widgetChats, (parsed && parsed.widgetChats) || {}),
        addToHome: Object.assign({}, def.addToHome, (parsed && parsed.addToHome) || {}),
        homePreview: Object.assign({}, def.homePreview, (parsed && parsed.homePreview) || {}),
        addSourceForm: Object.assign({}, def.addSourceForm, (parsed && parsed.addSourceForm) || {})
      });
    } catch (e) {
      return def;
    }
  }

  var state = loadState();
  var genTimer = null;

  function saveState() {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch (e) {}
  }

  function resolveEffectiveTheme(appearance) {
    if (appearance === 'dark') return 'dark';
    if (appearance === 'light') return 'light';
    return mediaQuery && mediaQuery.matches ? 'dark' : 'light';
  }

  function applyTheme() {
    var effective = resolveEffectiveTheme(state.appearance);
    document.documentElement.dataset.theme = effective;
    document.documentElement.dataset.appearance = state.appearance;
  }

  if (mediaQuery) {
    var onMediaChange = function () {
      if (state.appearance === 'system') {
        applyTheme();
        if (state.activeView === 'settings' && state.navStack.length === 0) {
          render();
        }
      }
    };
    if (mediaQuery.addEventListener) {
      mediaQuery.addEventListener('change', onMediaChange);
    } else if (mediaQuery.addListener) {
      mediaQuery.addListener(onMediaChange);
    }
  }

  function escapeHtml(str) {
    return String(str == null ? '' : str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function showToast(message) {
    var root = document.getElementById('toast-root');
    if (!root) return;
    var el = document.createElement('div');
    el.className = 'toast';
    el.textContent = message;
    root.appendChild(el);
    setTimeout(function () {
      if (el.parentNode) el.parentNode.removeChild(el);
    }, 2400);
  }

  function hasConnectedBYOK() {
    return state.providers.some(function (p) { return p.connected && p.apiKey; });
  }

  function getActiveProvider() {
    return state.providers.find(function (p) { return p.connected && p.apiKey; }) || state.providers[0];
  }

  function getWidget(id) {
    return state.widgets.find(function (w) { return w.id === id; }) || state.widgets[0] || null;
  }

  function countConnectedSources() {
    var n = state.nativeSources.filter(function (s) { return s.enabled; }).length;
    n += state.tokenSources.filter(function (s) { return s.enabled; }).length;
    n += state.remoteEndpoints.filter(function (s) { return s.enabled; }).length;
    return n;
  }

  function icon(name) {
    var icons = {
      widgets: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="8" height="8" rx="2"/><rect x="13" y="3" width="8" height="8" rx="2"/><rect x="3" y="13" width="8" height="8" rx="2"/><rect x="13" y="13" width="8" height="8" rx="2"/></svg>',
      create: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3l1.9 4.7L18.6 9.6l-4.7 1.9L12 16.2l-1.9-4.7L5.4 9.6l4.7-1.9L12 3z"/><path d="M19 15v6M16 18h6"/></svg>',
      gallery: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="16" rx="3"/><path d="M3 10h18M9 10v10"/></svg>',
      settings: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06A1.65 1.65 0 0 0 4.68 15a1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06A1.65 1.65 0 0 0 9 4.68a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06A1.65 1.65 0 0 0 19.4 9c.2.64.78 1.08 1.45 1.1H21a2 2 0 1 1 0 4h-.09c-.67.02-1.25.46-1.51 1z"/></svg>',
      back: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"><path d="M15 18l-6-6 6-6"/></svg>',
      chevron: '<svg class="chevron" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><path d="M9 18l6-6-6-6"/></svg>',
      search: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="11" cy="11" r="7"/><path d="M21 21l-4.35-4.35"/></svg>',
      send: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 19V5M5 12l7-7 7 7"/></svg>',
      key: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="7.5" cy="15.5" r="4.5"/><path d="M21 2l-9.6 9.6M15.5 7.5l3 3"/></svg>',
      shield: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/></svg>',
      database: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><ellipse cx="12" cy="5" rx="9" ry="3"/><path d="M21 12c0 1.66-4 3-9 3s-9-1.34-9-3"/><path d="M3 5v14c0 1.66 4 3 9 3s9-1.34 9-3V5"/></svg>',
      mcp: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="5" r="2.5"/><circle cx="5" cy="19" r="2.5"/><circle cx="19" cy="19" r="2.5"/><path d="M12 7.5v4l-5.5 5.5M12 11.5l5.5 5.5"/></svg>',
      phone: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="5" y="2" width="14" height="20" rx="3"/><path d="M12 18h.01"/></svg>',
      alert: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z"/><path d="M12 9v4M12 17h.01"/></svg>',
      coins: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="8" cy="8" r="6"/><path d="M18.09 10.37A6 6 0 1 1 10.34 18"/></svg>',
      menu: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"><path d="M4 7h16M4 12h16M4 17h10"/></svg>',
      plus: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>'
    };
    return icons[name] || '';
  }

  function renderWidgetCard(widget, opts) {
    opts = opts || {};
    var surface = opts.surface || 'default';
    var sizeClass = opts.size === 'small' ? ' widget-card--small' : (opts.size === 'large' ? ' widget-card--large' : '');
    var themeClass = 'widget-theme-' + (widget.theme || 'adaptive');
    var fontFamilyMap = {
      system: 'inherit',
      rounded: 'ui-rounded, "SF Pro Rounded", system-ui, sans-serif',
      serif: 'ui-serif, Georgia, serif',
      monospaced: 'ui-monospace, "SF Mono", Menlo, monospace'
    };
    var fontFamily = fontFamilyMap[widget.fontDesign || 'system'] || 'inherit';
    var fontStyle = (widget.fontScale === 'large' ? 'font-size: 108%;' : '') + 'font-family: ' + fontFamily + ';';
    var footerCost = widget.refreshMode === 'local'
      ? 'Free · Local · 0 cr'
      : (state.mode === 'byok'
        ? 'BYOK · ' + getActiveProvider().refreshModel + ' · ' + state.dailyCallsUsed + '/' + state.dailyCallCap
        : 'EventKit + AI · 1 cr/refresh · ' + state.dailyCallsUsed + '/' + state.dailyCallCap + ' calls today');

    var inner = '';

    if (widget.kind === 'meeting') {
      var bullets = (widget.data.bullets || []).map(function (b) {
        return '<li>' + escapeHtml(b) + '</li>';
      }).join('');
      inner = '<div class="widget-top">' +
        '<span class="widget-kicker">' + escapeHtml(widget.data.inMinutes) + '</span>' +
        '<button class="join-pill" data-action="join-meeting" data-id="' + widget.id + '">Join</button>' +
        '</div>' +
        '<div>' +
        '<div class="widget-headline">' + escapeHtml(widget.data.meetingTitle) + '</div>' +
        (opts.size !== 'small' ? '<ul class="widget-bullets">' + bullets + '</ul>' : '') +
        '</div>' +
        '<div class="widget-footer-line"><span>' + escapeHtml(footerCost) + '</span><span>' + (widget.onHomeScreen ? 'On Home Screen' : 'Calendar') + '</span></div>';
    } else if (widget.kind === 'launch') {
      var tasks = widget.data.tasks || [];
      var remaining = tasks.filter(function (t) { return !t.done; }).length;
      var doneCount = tasks.length - remaining;
      var filledDots = Math.max(2, Math.round((doneCount / Math.max(1, tasks.length)) * 10));
      var dotsHtml = '';
      if (widget.showProgress !== false) {
        for (var i = 0; i < 10; i++) {
          dotsHtml += '<div class="dot-cell' + (i < filledDots ? ' is-filled' : '') + '"></div>';
        }
      }
      var taskPills = tasks.map(function (t, idx) {
        return '<button class="task-pill' + (t.done ? ' is-done' : '') + '" data-action="toggle-launch-task" data-id="' + widget.id + '" data-index="' + idx + '">' +
          (t.done ? '✓ ' : '○ ') + escapeHtml(t.label) + '</button>';
      }).join('');
      inner = '<div class="widget-top">' +
        '<span class="widget-kicker">' + escapeHtml(widget.data.dateLabel) + '</span>' +
        '<span class="widget-kicker">' + remaining + ' task' + (remaining === 1 ? '' : 's') + ' left</span>' +
        '</div>' +
        '<div>' +
        '<div class="widget-headline">' + escapeHtml(widget.data.headline) + '</div>' +
        (dotsHtml ? '<div class="dot-matrix">' + dotsHtml + '</div>' : '') +
        (opts.size !== 'small' ? '<div class="task-checklist">' + taskPills + '</div>' : '') +
        '</div>' +
        '<div class="widget-footer-line"><span>Free · Local · 0 cr</span><span>' + (widget.onHomeScreen ? 'On Home Screen' : 'Tap task to check') + '</span></div>';
    } else if (widget.kind === 'pickleball') {
      var wins = widget.data.wins || 0;
      var losses = widget.data.losses || 0;
      var total = wins + losses;
      var pct = total > 0 ? Math.round((wins / total) * 100) : 0;
      inner = '<div class="widget-top">' +
        '<span class="widget-kicker">Pickleball · ' + pct + '% won</span>' +
        '<button class="lime-undo-btn" data-action="pickleball-undo" data-id="' + widget.id + '"' +
        ((widget.data.history && widget.data.history.length) ? '' : ' disabled') + '>Undo</button>' +
        '</div>' +
        '<div class="score-row">' +
        '<button class="score-tile" data-action="pickleball-point" data-id="' + widget.id + '" data-side="wins">' +
        '<div class="score-num">' + wins + '</div><div class="score-label">Wins</div></button>' +
        '<button class="score-tile" data-action="pickleball-point" data-id="' + widget.id + '" data-side="losses">' +
        '<div class="score-num">' + losses + '</div><div class="score-label">Losses</div></button>' +
        '</div>' +
        '<div class="widget-footer-line"><span>Free · Local · 0 cr</span><span>' + (widget.onHomeScreen ? 'On Home Screen' : 'Tap tile') + '</span></div>';
    } else if (widget.kind === 'water') {
      var cups = widget.data.cups || 0;
      var goal = widget.data.goal || 8;
      var ratio = Math.min(1, cups / Math.max(1, goal));
      var r = 27;
      var circ = 2 * Math.PI * r;
      var offset = circ * (1 - ratio);
      inner = '<div class="widget-top">' +
        '<span class="widget-kicker">Water Tracker</span>' +
        '<span class="badge badge--green">Local · 0 cr</span>' +
        '</div>' +
        '<div class="water-body">' +
        '<div class="water-ring-wrap">' +
        '<svg width="68" height="68" viewBox="0 0 68 68">' +
        '<circle cx="34" cy="34" r="' + r + '" fill="none" stroke="var(--surface-2)" stroke-width="7"></circle>' +
        '<circle cx="34" cy="34" r="' + r + '" fill="none" stroke="var(--accent)" stroke-width="7" stroke-linecap="round" ' +
        'stroke-dasharray="' + circ.toFixed(1) + '" stroke-dashoffset="' + offset.toFixed(1) + '" transform="rotate(-90 34 34)"></circle>' +
        '</svg>' +
        '<div class="water-ring-label">' + cups + '/' + goal + '</div>' +
        '</div>' +
        '<div style="flex:1">' +
        '<div class="widget-headline" style="margin:0">' + cups + ' of ' + goal + ' cups</div>' +
        '<div class="muted-text">' + (cups >= goal ? 'Daily goal reached!' : (goal - cups) + ' cups to goal') + '</div>' +
        '</div>' +
        '<button class="water-plus-btn" data-action="water-plus" data-id="' + widget.id + '">+1</button>' +
        '</div>' +
        '<div class="widget-footer-line"><span>Free · Local · 0 cr</span><span>' + (widget.onHomeScreen ? 'On Home Screen' : 'Tap +1') + '</span></div>';
    } else if (widget.kind === 'github') {
      var prs = (widget.data.prs || []).map(function (p) { return '<li>' + escapeHtml(p) + '</li>'; }).join('');
      inner = '<div class="widget-top">' +
        '<span class="widget-kicker">' + escapeHtml(widget.data.repo) + '</span>' +
        '<span class="badge badge--blue">' + widget.data.openCount + ' Open</span>' +
        '</div>' +
        '<div>' +
        '<div class="widget-headline">GitHub PRs & CI</div>' +
        (opts.size !== 'small' ? '<ul class="widget-bullets">' + prs + '</ul>' : '') +
        '</div>' +
        '<div class="widget-footer-line"><span>API Token · 0 credits</span><span>Read-Only PAT</span></div>';
    } else {
      var customBullets = (widget.data.bullets || []).map(function (b) {
        return '<li>' + escapeHtml(b) + '</li>';
      }).join('');
      inner = '<div class="widget-top">' +
        '<span class="widget-kicker">' + escapeHtml(widget.data.kicker || widget.title) + '</span>' +
        '<span class="badge ' + (widget.refreshMode === 'ai' ? 'badge--blue' : 'badge--green') + '">' +
        (widget.refreshMode === 'ai' ? 'AI' : 'Local') + '</span>' +
        '</div>' +
        '<div>' +
        '<div class="widget-headline">' + escapeHtml(widget.data.headline || widget.title) + '</div>' +
        (opts.size !== 'small' && customBullets ? '<ul class="widget-bullets">' + customBullets + '</ul>' : '') +
        '</div>' +
        '<div class="widget-footer-line"><span>' + escapeHtml(footerCost) + '</span><span>' + escapeHtml((widget.sources || ['Local']).join(' + ')) + '</span></div>';
    }

    var cardHtml = '<div class="widget-card ' + themeClass + sizeClass + '" data-surface="' + escapeHtml(surface) + '" style="' + fontStyle + '" ' +
      (opts.noInspect ? '' : 'data-action="open-widget-in-studio" data-id="' + widget.id + '"') + '>' +
      inner + '</div>';

    if (opts.noMeta) return cardHtml;

    return '<div class="widget-shell">' +
      cardHtml +
      '<div class="widget-meta-bar">' +
      '<span><strong>' + escapeHtml(widget.title) + '</strong> · ' + (widget.onHomeScreen ? 'On Home Screen' : 'Library only') + '</span>' +
      '<span class="widget-meta-actions">' +
      '<button class="mini-action-btn" data-action="open-ask-ai" data-id="' + widget.id + '">Ask</button>' +
      '<button class="mini-action-btn" data-action="open-widget-in-studio" data-id="' + widget.id + '">Edit</button>' +
      '</span></div></div>';
  }

  /* ==================== SCREENS ==================== */

  var OB_VIBES = {
    meetings: {
      title: 'Daily Meetings',
      sub: 'Calendar countdown & one-tap Join',
      dot: '#1D4ED8',
      prompt: 'Show my next calendar meeting with a countdown, key prep notes, and a Join button'
    },
    goals: {
      title: 'Goals & Countdowns',
      sub: 'Milestones & tappable checklists',
      dot: '#9F1239',
      prompt: 'Launch countdown to Jan 14 with QA, Pricing page, and Press kit checklist'
    },
    habits: {
      title: 'Habits & Scores',
      sub: 'Hydration rings & live match counters',
      dot: '#16A34A',
      prompt: 'Daily hydration water ring with an interactive 8-cup tap tracker'
    },
    dev: {
      title: 'Dev & Work Feeds',
      sub: 'GitHub PRs, Notion & custom tools',
      dot: '#2563EB',
      prompt: 'Track open GitHub pull requests and deployment status using my Remote MCP tools'
    }
  };

  function renderOnboarding() {
    var ob = state.onboarding || { step: 0, heroIdx: 0, demoCups: 6, demoTaskDone: false, triedInteractive: false, vibe: 'meetings' };
    var step = ob.step || 0;

    var progressPills = [0, 1, 2].map(function (idx) {
      var cls = idx === step ? 'is-active' : (idx < step ? 'is-done' : '');
      return '<span class="ob-pill ' + cls + '"></span>';
    }).join('');

    var topbar = '<div class="ob-topbar">' +
      (step > 0
        ? '<button class="nav-back-btn" data-action="ob-prev">' + icon('back') + '<span>Back</span></button>'
        : '<div style="width:68px"></div>') +
      '<div class="ob-progress" aria-label="Step ' + (step + 1) + ' of 3">' + progressPills + '</div>' +
      '<button class="nav-text-btn" data-action="onboarding-skip">Skip</button>' +
      '</div>';

    var stage = '';
    var footer = '';

    if (step === 0) {
      var heroes = [
        {
          label: 'Meeting',
          themeClass: 'widget-theme-cobalt',
          prompt: '"Show my next meeting with prep bullets and a Join button"',
          html: '<div class="widget-top"><span class="widget-kicker">In 24m</span>' +
            '<span class="join-pill">Join</span></div>' +
            '<div><div class="widget-headline">Budget review</div>' +
            '<ul class="widget-bullets"><li>Bring Q1 numbers</li><li>Decide team offsite</li><li>Cedar + video</li></ul></div>' +
            '<div class="widget-footer-line"><span>Apple Calendar</span><span>Live brief</span></div>'
        },
        {
          label: 'Countdown',
          themeClass: 'widget-theme-berry',
          prompt: '"Count down to Jan 14 launch with a 3-item checklist"',
          html: '<div class="widget-top"><span class="widget-kicker">Thu, Jan 14</span><span class="widget-kicker">2 tasks left</span></div>' +
            '<div><div class="widget-headline">Launch in 31 days</div>' +
            '<div class="dot-matrix"><div class="dot-cell is-filled"></div><div class="dot-cell is-filled"></div><div class="dot-cell is-filled"></div><div class="dot-cell is-filled"></div><div class="dot-cell"></div><div class="dot-cell"></div><div class="dot-cell"></div><div class="dot-cell"></div><div class="dot-cell"></div><div class="dot-cell"></div></div>' +
            '<div class="task-checklist"><span class="task-pill is-done">✓ QA</span><span class="task-pill">○ Pricing page</span><span class="task-pill">○ Press kit</span></div></div>' +
            '<div class="widget-footer-line"><span>On-device</span><span>Interactive</span></div>'
        },
        {
          label: 'Scoreboard',
          themeClass: 'widget-theme-lime',
          prompt: '"Build a pickleball scoreboard with Wins, Losses & Undo"',
          html: '<div class="widget-top"><span class="widget-kicker">Pickleball · 67% won</span><span class="lime-undo-btn">Undo</span></div>' +
            '<div class="score-row">' +
            '<div class="score-tile"><div class="score-num">4</div><div class="score-label">Wins</div></div>' +
            '<div class="score-tile"><div class="score-num">2</div><div class="score-label">Losses</div></div>' +
            '</div>' +
            '<div class="widget-footer-line"><span>On-device</span><span>Tap to score</span></div>'
        }
      ];
      var activeHero = heroes[ob.heroIdx % heroes.length];

      stage = '<div class="ob-stage">' +
        '<div class="stack-sm">' +
        '<span class="badge badge--blue" style="align-self:flex-start">AIWidgetMaker</span>' +
        '<h1 class="ob-heading">Widgets made from<br>a single sentence.</h1>' +
        '<p class="ob-sub">Describe what you want to glance at — AI designs a native iPhone Home Screen widget in seconds.</p>' +
        '</div>' +
        '<div class="ob-switcher-pills">' + heroes.map(function (h, i) {
          return '<button class="chip' + ((ob.heroIdx % heroes.length) === i ? ' is-active' : '') + '" data-action="ob-hero" data-idx="' + i + '">' + h.label + '</button>';
        }).join('') + '</div>' +
        '<div class="widget-card ' + activeHero.themeClass + '">' + activeHero.html + '</div>' +
        '<div class="ob-prompt-quote"><span class="ob-prompt-badge">Prompt</span><span>' + escapeHtml(activeHero.prompt) + '</span></div>' +
        '</div>';

      footer = '<div class="ob-footer">' +
        '<button class="btn btn--primary btn-full" data-action="ob-next">Continue</button>' +
        '</div>';
    } else if (step === 1) {
      var cups = ob.demoCups || 6;
      var goal = 8;
      var r = 27;
      var circ = 2 * Math.PI * r;
      var offset = circ * (1 - Math.min(1, cups / goal));
      var tasksLeft = ob.demoTaskDone ? 1 : 2;

      stage = '<div class="ob-stage">' +
        '<div class="stack-sm">' +
        '<span class="badge badge--green" style="align-self:flex-start">Interactive Widgets</span>' +
        '<h1 class="ob-heading">Tap right from your<br>Home Screen.</h1>' +
        '<p class="ob-sub">Log hydration, check off milestones, or tally scores directly inside the widget without opening an app.</p>' +
        '</div>' +
        '<div class="ob-playground">' +
        '<div class="widget-card widget-theme-adaptive">' +
        '<div class="widget-top"><span class="widget-kicker">Water Tracker</span><span class="badge badge--blue">Tap to log</span></div>' +
        '<div class="water-body">' +
        '<div class="water-ring-wrap">' +
        '<svg width="68" height="68" viewBox="0 0 68 68">' +
        '<circle cx="34" cy="34" r="' + r + '" fill="none" stroke="var(--surface-2)" stroke-width="7"></circle>' +
        '<circle cx="34" cy="34" r="' + r + '" fill="none" stroke="var(--accent)" stroke-width="7" stroke-linecap="round" ' +
        'stroke-dasharray="' + circ.toFixed(1) + '" stroke-dashoffset="' + offset.toFixed(1) + '" transform="rotate(-90 34 34)"></circle>' +
        '</svg>' +
        '<div class="water-ring-label">' + cups + '/' + goal + '</div>' +
        '</div>' +
        '<div style="flex:1"><div class="widget-headline" style="margin:0">' + cups + ' of ' + goal + ' cups</div>' +
        '<div class="muted-text">' + (cups >= goal ? 'Daily goal reached!' : (goal - cups) + ' cups to goal') + '</div></div>' +
        '<button class="water-plus-btn" data-action="ob-demo-water">+1</button>' +
        '</div></div>' +
        '<div class="widget-card widget-theme-berry" style="min-height:118px">' +
        '<div class="widget-top"><span class="widget-kicker">Launch Checklist</span><span class="widget-kicker">' + tasksLeft + ' task' + (tasksLeft === 1 ? '' : 's') + ' left</span></div>' +
        '<div class="task-checklist" style="margin-top:8px">' +
        '<span class="task-pill is-done">✓ QA</span>' +
        '<button class="task-pill' + (ob.demoTaskDone ? ' is-done' : '') + '" data-action="ob-demo-task">' + (ob.demoTaskDone ? '✓ ' : '○ ') + 'Pricing page</button>' +
        '<span class="task-pill">○ Press kit</span>' +
        '</div></div>' +
        '<div class="ob-feedback-pill' + (ob.triedInteractive ? ' is-live' : '') + '">' +
        (ob.triedInteractive ? '✓ Instant on-device update!' : 'Try tapping +1 or Pricing page above') +
        '</div>' +
        '</div></div>';

      footer = '<div class="ob-footer">' +
        '<button class="btn btn--primary btn-full" data-action="ob-next">Continue</button>' +
        '</div>';
    } else {
      var selVibe = ob.vibe || 'meetings';
      stage = '<div class="ob-stage">' +
        '<div class="stack-sm">' +
        '<span class="badge badge--blue" style="align-self:flex-start">Ready in seconds</span>' +
        '<h1 class="ob-heading">What do you want to<br>build first?</h1>' +
        '<p class="ob-sub">Pick a starting idea for your studio, or jump straight into a blank canvas.</p>' +
        '</div>' +
        '<div class="ob-vibe-grid">' +
        Object.keys(OB_VIBES).map(function (key) {
          var v = OB_VIBES[key];
          var selected = selVibe === key;
          return '<button class="ob-vibe-card' + (selected ? ' is-selected' : '') + '" data-action="ob-pick-vibe" data-vibe="' + key + '">' +
            '<div class="ob-vibe-head">' +
            '<span class="starter-dot" style="background:' + v.dot + '"></span>' +
            '<span class="ob-vibe-check">' + (selected ? '✓' : '') + '</span>' +
            '</div>' +
            '<div class="list-title" style="font-size:14px">' + escapeHtml(v.title) + '</div>' +
            '<div class="starter-card-sub">' + escapeHtml(v.sub) + '</div>' +
            '</button>';
        }).join('') +
        '</div>' +
        '<div class="ob-prompt-quote"><span class="ob-prompt-badge">Starter</span><span>"' + escapeHtml((OB_VIBES[selVibe] || OB_VIBES.meetings).prompt) + '"</span></div>' +
        '</div>';

      footer = '<div class="ob-footer">' +
        '<button class="btn btn--primary btn-full" data-action="ob-finish-vibe">Start Building</button>' +
        '<button class="btn btn--outline btn-full" data-action="onboarding-skip">Start with Blank Canvas</button>' +
        '</div>';
    }

    return '<div class="ob-shell">' + topbar + stage + footer + '</div>';
  }

  function renderRootHeader(title, rightHtml, opts) {
    opts = opts || {};
    var always = !!opts.alwaysFrosted;
    var headerClass = 'app-header ' + (always ? 'app-header--always' : 'app-header--root');
    return '<header class="' + headerClass + '">' +
      '<div class="nav-row">' +
      '<div style="display:flex;align-items:center;gap:6px;min-width:0">' +
      '<button class="nav-icon-btn" data-action="open-sidebar" aria-label="Open sidebar">' + icon('menu') + '</button>' +
      '<span class="nav-inline-root-title">' + escapeHtml(title) + '</span>' +
      '</div>' +
      (rightHtml ? '<div style="display:flex;align-items:center;gap:6px">' + rightHtml + '</div>' : '') +
      '</div>' +
      '</header>';
  }

  function renderLargeTitle(title, rightHtml) {
    return '<div class="nav-large-title-wrap">' +
      '<h1 class="nav-large-title">' + escapeHtml(title) + '</h1>' +
      (rightHtml || '') +
      '</div>';
  }

  function renderPushedHeader(title, rightHtml) {
    return '<header class="app-header">' +
      '<div class="nav-row nav-row--pushed">' +
      '<button class="nav-back-btn" data-action="nav-back">' + icon('back') + '<span>Back</span></button>' +
      '<div class="nav-title-inline">' + escapeHtml(title) + '</div>' +
      '<div style="min-width:64px;display:flex;justify-content:flex-end">' + (rightHtml || '') + '</div>' +
      '</div>' +
      '</header>';
  }

  function renderWidgetsTab() {
    var filters = [
      { id: 'all', label: 'All (' + state.widgets.length + ')' },
      { id: 'home', label: 'On Home Screen' },
      { id: 'local', label: 'Free · Local' },
      { id: 'ai', label: state.mode === 'byok' ? 'AI · BYOK' : 'AI · Credits' }
    ];

    var filtered = state.widgets.filter(function (w) {
      if (state.widgetsFilter === 'home') return w.onHomeScreen;
      if (state.widgetsFilter === 'local') return w.refreshMode === 'local';
      if (state.widgetsFilter === 'ai') return w.refreshMode === 'ai';
      return true;
    });

    var filterHtml = '<div class="chip-row">' + filters.map(function (f) {
      return '<button class="chip' + (state.widgetsFilter === f.id ? ' is-active' : '') + '" data-action="set-widgets-filter" data-filter="' + f.id + '">' + escapeHtml(f.label) + '</button>';
    }).join('') + '</div>';

    var bodyHtml = '';
    if (state.widgets.length === 0) {
      bodyHtml = '<div class="empty-state">' +
        '<div style="font-size:18px;font-weight:700">No Widgets Yet</div>' +
        '<p class="muted-text" style="margin:0">Create your first custom widget or explore starter templates.</p>' +
        '<div style="display:flex;gap:10px;flex-wrap:wrap;justify-content:center;margin-top:6px">' +
        '<button class="btn btn--primary btn--sm" data-action="new-blank-studio">Create New Widget</button>' +
        '<button class="btn btn--secondary btn--sm" data-action="go-gallery-local">Browse Offline Templates</button>' +
        '</div></div>';
    } else if (filtered.length === 0) {
      bodyHtml = '<div class="empty-state">' +
        '<div style="font-size:16px;font-weight:700">No widgets match this filter</div>' +
        '<button class="btn btn--secondary btn--sm" data-action="set-widgets-filter" data-filter="all">Show All Widgets</button>' +
        '</div>';
    } else {
      bodyHtml = '<div class="widget-grid">' + filtered.map(function (w) {
        return renderWidgetCard(w, {});
      }).join('') + '</div>';
    }

    var utilitiesHtml = '<div class="section-label">Surfaces, Remote MCP & Diagnostics</div>' +
      '<div class="grouped-list">' +
      '<button class="list-row list-row--interactive" data-action="push-view" data-view="homescreen-preview">' +
      '<div class="list-row-left"><div class="list-icon">' + icon('phone') + '</div>' +
      '<div><div class="list-title">Home Screen & Surfaces Preview</div>' +
      '<div class="list-subtitle">Test Small, Medium, Large, Lock Screen & StandBy</div></div></div>' +
      '<div class="list-row-right"><span>Preview</span>' + icon('chevron') + '</div></button>' +
      '<button class="list-row list-row--interactive" data-action="push-view" data-view="data-sources">' +
      '<div class="list-row-left"><div class="list-icon list-icon--green">' + icon('mcp') + '</div>' +
      '<div><div class="list-title">Data Sources, Tokens & Remote MCP</div>' +
      '<div class="list-subtitle">' + countConnectedSources() + ' active · EventKit, PATs & Streamable HTTP MCP</div></div></div>' +
      '<div class="list-row-right"><span>Manage</span>' + icon('chevron') + '</div></button>' +
      '<button class="list-row list-row--interactive" data-action="push-view" data-view="error-states">' +
      '<div class="list-row-left"><div class="list-icon list-icon--amber">' + icon('alert') + '</div>' +
      '<div><div class="list-title">Widget States & Error Simulator</div>' +
      '<div class="list-subtitle">Simulate 429 rate limit, 7d inactivity, 0 credits & Keychain errors</div></div></div>' +
      '<div class="list-row-right"><span>Simulate</span>' + icon('chevron') + '</div></button>' +
      '</div>';

    return renderRootHeader('My Widgets') +
      '<main class="app-main">' +
      renderLargeTitle('My Widgets', '<button class="btn btn--primary btn--sm" data-action="new-blank-studio">+ New</button>') +
      filterHtml + bodyHtml + utilitiesHtml + '</main>';
  }

  function ensureWidgetChat(w) {
    if (!w) return [];
    state.widgetChats = state.widgetChats || {};
    if (!state.widgetChats[w.id] || state.widgetChats[w.id].length === 0) {
      state.widgetChats[w.id] = [
        {
          role: 'assistant',
          text: 'Loaded "' + w.title + '". Preview sizes below, tweak the prompt, or tap ⚙ for permissions and refresh cadence.',
          widgetId: w.id
        }
      ];
    }
    return state.widgetChats[w.id];
  }

  function getStudioMessages() {
    var s = state.studio;
    if (s.draftWidgetId) {
      var w = state.widgets.find(function (item) { return item.id === s.draftWidgetId; });
      if (w) return ensureWidgetChat(w);
    }
    return s.messages || [];
  }

  function renderCreateTab() {
    var s = state.studio;
    var draftW = s.draftWidgetId ? state.widgets.find(function (item) { return item.id === s.draftWidgetId; }) : null;
    var messages = getStudioMessages();
    var hasMessages = messages.length > 0;

    var threadHtml = '';
    if (!hasMessages && !s.generating) {
      threadHtml = '<div class="create-empty">' +
        '<div class="hero-widget-triptych" aria-hidden="true">' +
        '<div class="triptych-card triptych-card--left">' +
        '<span style="font-size:11px;font-weight:700;opacity:.85">Launch</span>' +
        '<div style="font-size:17px;font-weight:800">31 days</div>' +
        '<span style="font-size:11px;opacity:.8">2 left · Free</span>' +
        '</div>' +
        '<div class="triptych-card triptych-card--right">' +
        '<span style="font-size:11px;font-weight:700;opacity:.8">Pickleball</span>' +
        '<div style="font-size:20px;font-weight:800">4 : 2</div>' +
        '<span style="font-size:11px;font-weight:600">67% won</span>' +
        '</div>' +
        '<div class="triptych-card triptych-card--center">' +
        '<div class="row-between"><span style="font-size:11px;font-weight:700;opacity:.88">In 24m</span>' +
        '<span style="background:#fff;color:#1D4ED8;padding:2px 7px;border-radius:999px;font-size:11px;font-weight:700">Join</span></div>' +
        '<div style="font-size:15px;font-weight:800">Budget review</div>' +
        '<span style="font-size:11px;opacity:.88">Cedar + video</span>' +
        '</div>' +
        '</div>' +
        '<div class="stack-sm" style="max-width:420px">' +
        '<h1 class="nav-large-title" style="font-size:26px">What widget should we build?</h1>' +
        '<p class="muted-text" style="margin:0;font-size:14px">Describe any widget built from native SwiftUI components — live, fast, and interactive.</p>' +
        '</div>' +
        '<div class="starter-grid">' +
        '<button class="starter-card" data-action="studio-chip" data-prompt="Morning meeting brief with EventKit countdown and Join pill">' +
        '<div class="starter-card-title"><span class="starter-dot" style="background:#1D4ED8"></span>Morning meeting brief</div>' +
        '<div class="starter-card-sub">Next calendar event, countdown & Join</div>' +
        '</button>' +
        '<button class="starter-card" data-action="studio-chip" data-prompt="Launch countdown to Jan 14 with QA, Pricing page, and Press kit checklist">' +
        '<div class="starter-card-title"><span class="starter-dot" style="background:#9F1239"></span>Launch countdown</div>' +
        '<div class="starter-card-sub">Days left + tappable checklist (0 cr)</div>' +
        '</button>' +
        '<button class="starter-card" data-action="studio-chip" data-prompt="Bind Remote MCP mcp.myserver.dev/mcp tools for PRs and deploy status">' +
        '<div class="starter-card-title"><span class="starter-dot" style="background:#16A34A"></span>GitHub & Remote MCP</div>' +
        '<div class="starter-card-sub">Open PRs & live deploy tools</div>' +
        '</button>' +
        '<button class="starter-card" data-action="studio-chip" data-prompt="Daily hydration water ring with 8-cup tap tracker">' +
        '<div class="starter-card-title"><span class="starter-dot" style="background:#2563EB"></span>Daily hydration ring</div>' +
        '<div class="starter-card-sub">One-tap 8-cup tracker (Free · Local)</div>' +
        '</button>' +
        '</div>' +
        '<button class="nav-text-btn" style="min-height:36px;font-size:13px" data-action="go-gallery-local">Browse offline templates in Gallery ›</button>' +
        '</div>';
    } else {
      var msgsHtml = messages.map(function (m) {
        if (m.role === 'user') {
          return '<div class="chat-msg-user">' + escapeHtml(m.text) + '</div>';
        }
        if (m.kind === 'nocredits') {
          return '<div class="chat-msg-assistant">' +
            '<div class="row-between"><span class="badge badge--amber">No Credits Remaining</span></div>' +
            '<div class="chat-msg-text">' + escapeHtml(m.text) + '</div>' +
            '<div style="display:flex;gap:8px;flex-wrap:wrap">' +
            '<button class="btn btn--primary btn--sm" data-action="open-paywall">Buy Credits</button>' +
            '<button class="btn btn--secondary btn--sm" data-action="open-provider" data-provider="anthropic">Add Free BYOK Key</button>' +
            '</div></div>';
        }
        var w = m.widgetId ? state.widgets.find(function (item) { return item.id === m.widgetId; }) : null;
        var widgetBlock = '';
        if (w) {
          var hasMcp = w.sources && w.sources.some(function (src) { return src.indexOf('MCP') !== -1; });
          widgetBlock = '<div style="display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:8px">' +
            '<div class="segmented" style="min-width:128px">' +
            ['small', 'medium', 'large'].map(function (sz) {
              return '<button class="segmented-btn' + (s.size === sz ? ' is-active' : '') + '" data-action="studio-size" data-size="' + sz + '">' + sz.charAt(0).toUpperCase() + '</button>';
            }).join('') +
            '</div>' +
            '<div class="segmented">' +
            ['default', 'dark', 'tinted'].map(function (sf) {
              var lbl = sf === 'default' ? 'Light' : (sf === 'dark' ? 'Dark' : 'Tinted');
              return '<button class="segmented-btn' + (s.surface === sf ? ' is-active' : '') + '" data-action="studio-surface" data-surface="' + sf + '">' + lbl + '</button>';
            }).join('') +
            '</div></div>' +
            renderWidgetCard(w, { noMeta: true, noInspect: true, size: s.size, surface: s.surface }) +
            '<div class="spec-pills">' +
            '<span class="badge badge--green">' + (w.refreshMode === 'local' ? 'Free · Local ✓' : 'AI · 1 cr/refresh') + '</span>' +
            '<span class="badge badge--blue">Local Storage ✓</span>' +
            '<span class="badge badge--blue">AppIntent Buttons ✓</span>' +
            (hasMcp ? '<span class="badge badge--green">Remote MCP ✓</span>' : '') +
            '</div>' +
            '<div style="display:grid;grid-template-columns:1fr 1fr;gap:8px">' +
            '<button class="btn btn--primary btn--sm" data-action="open-add-home" data-id="' + w.id + '">Add to Home</button>' +
            '<button class="btn btn--secondary btn--sm" data-action="open-ask-ai" data-id="' + w.id + '">Ask Widget</button>' +
            '</div>';
        }
        return '<div class="chat-msg-assistant">' +
          '<div class="chat-msg-text">' + escapeHtml(m.text) + '</div>' +
          widgetBlock +
          '</div>';
      }).join('');

      var genHtml = '';
      if (s.generating) {
        var steps = ['Synthesizing layout nodes...', 'Validating WidgetKit JSON schema', 'Checking permissions & Remote MCP scope'];
        genHtml = '<div class="chat-msg-assistant">' +
          '<div class="list-title" style="font-size:13px">Building WidgetKit Spec…</div>' +
          steps.map(function (label, idx) {
            var cls = idx < s.genStep ? 'is-done' : (idx === s.genStep ? 'is-active' : '');
            var prefix = idx < s.genStep ? '✓' : (idx === s.genStep ? '◔' : '○');
            return '<div class="gen-step ' + cls + '"><span>' + prefix + '</span><span>' + label + '</span></div>';
          }).join('') +
          '</div>';
      }

      var escalationHtml = '';
      if (s.pendingEscalation) {
        escalationHtml = '<div class="escalation-card">' +
          '<div class="row-between"><div class="list-title">Edit Access Escalation</div><span class="badge badge--amber">Review Intent</span></div>' +
          '<div class="muted-text">This prompt requests modification rights to existing WidgetKit timeline parameters:</div>' +
          '<div class="code-intent">&lt;Intent&gt; Enable Background Refresh (Auto iOS) + bind Remote MCP read-only tool &lt;/Intent&gt;</div>' +
          '<div style="display:grid;grid-template-columns:1fr 1fr;gap:8px">' +
          '<button class="btn btn--secondary btn--sm" data-action="studio-escalation-keep">Keep Previous</button>' +
          '<button class="btn btn--primary btn--sm" data-action="studio-escalation-approve">Approve Update</button>' +
          '</div></div>';
      }

      threadHtml = msgsHtml + genHtml + escalationHtml;
    }

    var refineChips = draftW
      ? '<div class="chip-row">' +
        '<button class="chip" style="min-height:30px;font-size:12px" data-action="studio-chip" data-prompt="Use larger text for key numbers">Larger text</button>' +
        '<button class="chip" style="min-height:30px;font-size:12px" data-action="studio-chip" data-prompt="Add progress bar indicator">Add progress bar</button>' +
        '<button class="chip" style="min-height:30px;font-size:12px" data-action="studio-chip" data-prompt="Connect Apple Reminders tasks">Connect Reminders</button>' +
        '<button class="chip" style="min-height:30px;font-size:12px" data-action="studio-chip" data-prompt="Bind Remote MCP mcp.myserver.dev/mcp tools">Connect Remote MCP</button>' +
        '<button class="chip" style="min-height:30px;font-size:12px" data-action="studio-chip" data-prompt="Change palette to deep berry">Change palette</button>' +
        '</div>'
      : '';

    var costHint = state.mode === 'byok'
      ? (hasConnectedBYOK() ? 'BYOK · ' + getActiveProvider().builderModel + ' ($0 fee)' : 'No BYOK key saved — connect in Settings')
      : ('~5 credits per build · ' + state.credits + ' credits left');

    var placeholder = draftW ? 'Ask AI to tweak "' + draftW.title + '"...' : 'Describe a widget to build...';

    var dockHtml = '<div class="chat-dock">' +
      refineChips +
      '<div class="chat-input-pill">' +
      '<textarea id="studio-prompt" class="chat-textarea" rows="1" placeholder="' + escapeHtml(placeholder) + '">' + escapeHtml(s.prompt) + '</textarea>' +
      '<button id="studio-send-btn" class="send-circle-btn" data-action="studio-submit"' + (s.generating ? ' disabled' : '') + ' aria-label="Send prompt">' + icon('send') + '</button>' +
      '</div>' +
      '<div class="chat-dock-meta"><span>' + escapeHtml(costHint) + '</span><span>Shift+Enter for new line</span></div>' +
      '</div>';

    var headerPrimary = draftW ? draftW.title : 'Widget Studio';
    var headerSub = draftW ? 'Editing in Studio' : 'New Widget';
    var rightHeader = draftW
      ? '<button class="btn btn--primary btn--sm" data-action="open-add-home" data-id="' + draftW.id + '">Add</button>' +
        '<button class="nav-icon-btn" data-action="open-widget-settings" data-id="' + draftW.id + '" aria-label="Widget Settings">' + icon('settings') + '</button>'
      : '<button class="nav-text-btn" style="min-height:36px" data-action="go-view" data-view="gallery">Gallery</button>';

    var createHeaderHtml = '<header class="app-header app-header--always">' +
      '<div class="nav-row">' +
      '<button class="nav-icon-btn" data-action="open-sidebar" aria-label="Open sidebar">' + icon('menu') + '</button>' +
      '<div class="nav-brand-title">' +
      '<span class="nav-brand-mark">' + icon('create') + '</span>' +
      '<div class="nav-brand-text">' +
      '<span class="nav-brand-name">' + escapeHtml(headerPrimary) + '</span>' +
      '<span class="nav-brand-sub">' + escapeHtml(headerSub) + '</span>' +
      '</div></div>' +
      '<div style="display:flex;align-items:center;gap:2px">' + rightHeader + '</div>' +
      '</div></header>';

    return createHeaderHtml +
      '<div class="create-shell">' +
      '<div id="create-thread" class="create-thread">' + threadHtml + '</div>' +
      dockHtml +
      '</div>';
  }

  function getFilteredTemplates() {
    var q = (state.gallerySearch || '').trim().toLowerCase();
    return GALLERY_TEMPLATES.filter(function (tpl) {
      var catMatch = state.galleryFilter === 'all' ||
        (state.galleryFilter === 'Free · Local' ? tpl.kind === 'local' : tpl.category === state.galleryFilter);
      var qMatch = !q || tpl.title.toLowerCase().indexOf(q) !== -1 || tpl.subtitle.toLowerCase().indexOf(q) !== -1 || tpl.sourceLabel.toLowerCase().indexOf(q) !== -1;
      return catMatch && qMatch;
    });
  }

  function renderTemplatePreviewBody(tpl) {
    if (tpl.previewKind === 'water') {
      return '<div class="row-between" style="margin-top:6px"><div><strong style="font-size:20px">' + state.galleryWaterDemo + '/8 cups</strong><div class="muted-text">Tap to test</div></div>' +
        '<button class="water-plus-btn" data-action="gallery-water-plus">+1</button></div>';
    }
    if (tpl.previewKind === 'pickleball') {
      var tot = state.galleryPickleWins + state.galleryPickleLosses;
      var pct = Math.round((state.galleryPickleWins / Math.max(1, tot)) * 100);
      return '<div class="row-between" style="margin-top:6px"><strong style="font-size:20px">' + state.galleryPickleWins + '–' + state.galleryPickleLosses + ' · ' + pct + '% won</strong>' +
        '<button class="lime-undo-btn" data-action="gallery-pickle-win">Win +1</button></div>';
    }
    if (tpl.previewKind === 'github') {
      return '<div style="margin-top:6px;font-size:12px"><strong>aiwidgetmaker/ios-app · 3 Open</strong><div class="muted-text">#412 Fix WidgetKit · #415 Keychain BYOK</div></div>';
    }
    if (tpl.previewKind === 'health') {
      return '<div style="margin-top:6px"><strong style="font-size:20px">8,420 steps</strong> <span class="muted-text">· 480 kcal</span></div>';
    }
    return '';
  }

  function renderGalleryGridHtml() {
    var list = getFilteredTemplates();
    if (list.length === 0) {
      return '<div class="empty-state"><div style="font-size:16px;font-weight:700">No templates found</div>' +
        '<p class="muted-text" style="margin:0">Try clearing your search or switching categories.</p></div>';
    }
    return '<div class="gallery-grid">' + list.map(function (tpl) {
      var bgStyle = tpl.theme === 'cobalt' ? 'background:#1D4ED8;color:#fff'
        : tpl.theme === 'berry' ? 'background:#9F1239;color:#fff'
        : tpl.theme === 'lime' ? 'background:#D9F99D;color:#1A2E05'
        : 'background:var(--surface-2);color:var(--text)';
      return '<div class="template-card">' +
        '<div class="template-mini-preview" style="' + bgStyle + '">' +
        '<div class="row-between"><span style="font-size:12px;font-weight:600;opacity:.88">' + escapeHtml(tpl.sourceLabel) + '</span>' +
        '<span class="badge" style="background:rgba(255,255,255,0.92);color:#0F172A">' + escapeHtml(tpl.costLabel) + '</span></div>' +
        '<div style="font-size:18px;font-weight:700">' + escapeHtml(tpl.title) + '</div>' +
        renderTemplatePreviewBody(tpl) +
        '</div>' +
        '<div class="muted-text" style="min-height:36px">' + escapeHtml(tpl.subtitle) + '</div>' +
        '<div class="template-actions">' +
        '<button class="btn btn--primary btn--sm" data-action="use-template" data-tpl="' + tpl.id + '">Use Template</button>' +
        '<button class="btn btn--secondary btn--sm" data-action="customize-template" data-tpl="' + tpl.id + '">Customize</button>' +
        '</div></div>';
    }).join('') + '</div>';
  }

  function renderGalleryTab() {
    var cats = ['all', 'Free · Local', 'Productivity', 'Developer', 'Calendar & Health'];
    var searchHtml = '<div class="search-wrap">' + icon('search') +
      '<input id="gallery-search" class="search-input" type="search" placeholder="Search GitHub, Remote MCP, HealthKit, or offline..." value="' + escapeHtml(state.gallerySearch) + '">' +
      (state.gallerySearch ? '<button class="search-clear" data-action="clear-gallery-search" aria-label="Clear search">✕</button>' : '') +
      '</div>';

    var chipsHtml = '<div class="chip-row">' + cats.map(function (c) {
      return '<button class="chip' + (state.galleryFilter === c ? ' is-active' : '') + '" data-action="set-gallery-filter" data-filter="' + escapeHtml(c) + '">' + (c === 'all' ? 'All' : escapeHtml(c)) + '</button>';
    }).join('') + '</div>';

    return renderRootHeader('Gallery') +
      '<main class="app-main">' +
      renderLargeTitle('Gallery') +
      '<div class="muted-text">Works offline with zero credits or keys — customize any template with AI.</div>' +
      searchHtml + chipsHtml + '<div id="gallery-results">' + renderGalleryGridHtml() + '</div></main>';
  }

  function renderSettingsTab() {
    var effective = resolveEffectiveTheme(state.appearance);
    var appearanceSub = state.appearance === 'system'
      ? 'Following OS theme (currently ' + (effective === 'dark' ? 'Dark' : 'Light') + ')'
      : 'Locked to ' + (state.appearance === 'dark' ? 'Clean Dark' : 'Light') + ' appearance';

    var appearanceSection = '<div class="section-label">Appearance</div>' +
      '<div class="card stack-sm">' +
      '<div class="row-between"><div><div class="list-title">Theme</div><div class="list-subtitle">' + escapeHtml(appearanceSub) + '</div></div></div>' +
      '<div class="segmented" role="group" aria-label="App Appearance">' +
      ['system', 'light', 'dark'].map(function (opt) {
        var lbl = opt.charAt(0).toUpperCase() + opt.slice(1);
        return '<button class="segmented-btn' + (state.appearance === opt ? ' is-active' : '') + '" data-action="set-appearance" data-appearance="' + opt + '">' + lbl + '</button>';
      }).join('') +
      '</div></div>';

    var aiModeSection = '<div class="section-label">AI Mode & Credits</div>' +
      '<div class="card stack-md">' +
      '<div class="segmented" role="group" aria-label="AI Mode">' +
      '<button class="segmented-btn' + (state.mode === 'credits' ? ' is-active' : '') + '" data-action="set-ai-mode" data-mode="credits">Credits (Hosted)</button>' +
      '<button class="segmented-btn' + (state.mode === 'byok' ? ' is-active' : '') + '" data-action="set-ai-mode" data-mode="byok">BYOK (Free)</button>' +
      '</div>' +
      (state.mode === 'credits'
        ? '<div class="row-between"><div><div style="font-size:22px;font-weight:700">' + state.credits + ' credits remaining</div><div class="muted-text">50 free starter credits on install · Never expire</div></div>' +
          '<button class="btn btn--primary btn--sm" data-action="open-paywall">Buy Credits</button></div>'
        : '<div class="row-between"><div><div style="font-size:18px;font-weight:700;color:var(--green)">BYOK Is 100% Free Forever</div>' +
          '<div class="muted-text">Keys stay in iOS Keychain and never touch our servers.</div></div>' +
          '<span class="badge badge--green">$0 App Fee</span></div>') +
      '<button class="list-row list-row--interactive" style="padding:10px 0 0;border-top:1px solid var(--border);border-bottom:none;min-height:44px" data-action="push-view" data-view="ledger">' +
      '<div class="list-row-left"><div class="list-icon">' + icon('coins') + '</div><div><div class="list-title">Usage & History</div><div class="list-subtitle">' + state.dailyCallsUsed + ' / ' + state.dailyCallCap + ' AI calls today</div></div></div>' +
      '<div class="list-row-right"><span>View Ledger</span>' + icon('chevron') + '</div></button>' +
      '</div>';

    var providersHtml = '<div class="section-label">BYOK AI Providers (iOS Keychain)</div>' +
      '<div class="grouped-list">' + state.providers.map(function (p) {
        var badge = p.connected && p.apiKey
          ? '<span class="badge badge--green">Connected</span>'
          : '<span class="badge badge--muted">Not configured</span>';
        var sub = p.connected && p.apiKey ? (p.apiKey + ' · ' + p.builderModel) : (p.id === 'custom' ? 'Local or OpenAI-compatible URL' : 'Tap to add Keychain API key');
        return '<button class="list-row list-row--interactive" data-action="open-provider" data-provider="' + p.id + '">' +
          '<div class="list-row-left"><div class="list-icon ' + (p.connected ? 'list-icon--green' : 'list-icon--neutral') + '">' + icon('key') + '</div>' +
          '<div><div class="list-title">' + escapeHtml(p.name) + '</div>' +
          '<div class="list-subtitle">' + escapeHtml(sub) + '</div></div></div>' +
          '<div class="list-row-right">' + badge + icon('chevron') + '</div></button>';
      }).join('') + '</div>';

    var primaryProv = state.providers[0];
    var refreshProv = state.providers[1];
    var routingHtml = '<div class="section-label">Dual-Model Cost Routing</div>' +
      '<div class="grouped-list">' +
      '<button class="list-row list-row--interactive" data-action="open-provider" data-provider="anthropic">' +
      '<div class="list-row-left"><div><div class="list-title">Builder Model (Create & Edit)</div><div class="list-subtitle">High layout reasoning</div></div></div>' +
      '<div class="list-row-right"><span>' + escapeHtml(primaryProv.builderModel) + '</span>' + icon('chevron') + '</div></button>' +
      '<button class="list-row list-row--interactive" data-action="open-provider" data-provider="gemini">' +
      '<div class="list-row-left"><div><div class="list-title">Refresh & Ask Model</div><div class="list-subtitle">~20× lower cost</div></div></div>' +
      '<div class="list-row-right"><span>' + escapeHtml(refreshProv.refreshModel) + '</span>' + icon('chevron') + '</div></button>' +
      '<div class="list-row">' +
      '<div class="list-row-left"><div><div class="list-title">Daily AI Call Cap</div><div class="list-subtitle">Per widget limit · ' + state.dailyCallsUsed + '/' + state.dailyCallCap + ' used</div></div></div>' +
      '<div class="stepper">' +
      '<button class="stepper-btn" data-action="step-cap" data-delta="-5" aria-label="Decrease daily cap">−</button>' +
      '<span class="stepper-val">' + state.dailyCallCap + '</span>' +
      '<button class="stepper-btn" data-action="step-cap" data-delta="5" aria-label="Increase daily cap">+</button>' +
      '</div></div></div>';

    var mcpCount = state.remoteEndpoints.filter(function (e) { return e.enabled; }).length;
    var dataPrivacyHtml = '<div class="section-label">Data, Remote MCP & Privacy</div>' +
      '<div class="grouped-list">' +
      '<button class="list-row list-row--interactive" data-action="push-view" data-view="data-sources">' +
      '<div class="list-row-left"><div class="list-icon">' + icon('mcp') + '</div><div><div class="list-title">Data Sources, Tokens & Remote MCP</div>' +
      '<div class="list-subtitle">' + countConnectedSources() + ' connected · ' + mcpCount + ' MCP server active</div></div></div>' +
      '<div class="list-row-right">' + icon('chevron') + '</div></button>' +
      '<button class="list-row list-row--interactive" data-action="open-privacy-consent">' +
      '<div class="list-row-left"><div class="list-icon list-icon--green">' + icon('shield') + '</div><div><div class="list-title">Third-Party AI Data Disclosure</div><div class="list-subtitle">Guideline 5.1.2(i) · ' + (state.aiConsentAccepted ? 'Accepted' : 'Review before AI calls') + '</div></div></div>' +
      '<div class="list-row-right">' + icon('chevron') + '</div></button>' +
      '<button class="list-row list-row--interactive" data-action="push-view" data-view="homescreen-preview">' +
      '<div class="list-row-left"><div class="list-icon">' + icon('phone') + '</div><div><div class="list-title">Home Screen & WidgetKit Preview</div><div class="list-subtitle">Default, Dark, Tinted, Lock Screen & StandBy</div></div></div>' +
      '<div class="list-row-right">' + icon('chevron') + '</div></button>' +
      '<button class="list-row list-row--interactive" data-action="push-view" data-view="error-states">' +
      '<div class="list-row-left"><div class="list-icon list-icon--amber">' + icon('alert') + '</div><div><div class="list-title">Widget States & Error Simulator</div><div class="list-subtitle">Rate limit 429, 7d pause, 0 credits & auth checks</div></div></div>' +
      '<div class="list-row-right">' + icon('chevron') + '</div></button>' +
      '<button class="list-row list-row--interactive" data-action="export-backup">' +
      '<div class="list-row-left"><div class="list-icon list-icon--neutral">' + icon('widgets') + '</div><div><div class="list-title">Export Local Widget Backup</div><div class="list-subtitle">Download JSON (API keys & MCP secrets excluded)</div></div></div>' +
      '<div class="list-row-right"><span>JSON</span>' + icon('chevron') + '</div></button>' +
      '<button class="list-row list-row--interactive" data-action="clear-cache">' +
      '<div class="list-row-left"><div class="list-icon list-icon--neutral">' + icon('database') + '</div><div><div class="list-title">Clear Widget Cache</div><div class="list-subtitle">Purge stale WidgetKit timeline snapshots</div></div></div>' +
      '<div class="list-row-right">' + icon('chevron') + '</div></button>' +
      '<button class="list-row list-row--interactive" data-action="replay-onboarding">' +
      '<div class="list-row-left"><div class="list-icon list-icon--neutral">' + icon('create') + '</div><div><div class="list-title">Replay Onboarding</div><div class="list-subtitle">Preview welcome flow & starter setup</div></div></div>' +
      '<div class="list-row-right">' + icon('chevron') + '</div></button>' +
      '<button class="list-row list-row--interactive" data-action="reset-demo">' +
      '<div class="list-row-left"><div class="list-icon list-icon--red">' + icon('alert') + '</div><div><div class="list-title" style="color:var(--red)">Reset Demo Data</div><div class="list-subtitle">Restore defaults, Remote MCP & system theme</div></div></div>' +
      '<div class="list-row-right"></div></button>' +
      '</div>';

    return renderRootHeader('Settings') +
      '<main class="app-main">' +
      renderLargeTitle('Settings') +
      appearanceSection + aiModeSection + providersHtml + routingHtml + dataPrivacyHtml + '</main>';
  }

  /* ==================== PUSHED DETAIL SCREENS ==================== */

  function renderInspectorView(params) {
    var w = getWidget(params && params.widgetId);
    if (!w) {
      return renderPushedHeader('Widget Inspector') + '<main class="app-main app-main--pushed"><div class="empty-state">Widget not found.</div></main>';
    }
    var previewSize = state.inspectorPreviewSize || 'medium';
    var previewWrapStyle = previewSize === 'small' ? 'max-width:190px;margin:0 auto;' : (previewSize === 'large' ? 'min-height:260px;' : '');
    var themes = ['adaptive', 'obsidian', 'slate', 'cream', 'cobalt', 'berry', 'lime', 'teal', 'sky', 'amber', 'plum', 'emerald'];
    var themeHex = { adaptive: '#FFFFFF', obsidian: '#0F172A', slate: '#334155', cream: '#FEF3C7', cobalt: '#1D4ED8', berry: '#9F1239', lime: '#D9F99D', teal: '#0F766E', sky: '#0284C7', amber: '#D97706', plum: '#6D28D9', emerald: '#047857' };
    var d = w.data || {};
    var stringKeys = Object.keys(d).filter(function (k) { return typeof d[k] === 'string'; });
    var numberKeys = Object.keys(d).filter(function (k) { return typeof d[k] === 'number'; });
    var checklistKeys = Object.keys(d).filter(function (k) { return Array.isArray(d[k]) && d[k].length > 0 && typeof d[k][0] === 'object' && 'done' in d[k][0]; });
    function humanKey(k) { return k.replace(/([a-z])([A-Z])/g, '$1 $2').replace(/_/g, ' ').replace(/^./, function (c) { return c.toUpperCase(); }); }

    var contentEditorHtml = '';
    if (stringKeys.length || numberKeys.length || checklistKeys.length) {
      contentEditorHtml = '<div class="section-label">Edit Content (Free · 0 cr)</div><div class="card stack-sm">' +
        stringKeys.map(function (k) {
          return '<div><div class="list-subtitle" style="margin-bottom:4px">' + escapeHtml(humanKey(k)) + '</div>' +
            '<input class="text-input" type="text" data-action="inspector-data-str" data-id="' + w.id + '" data-key="' + escapeHtml(k) + '" value="' + escapeHtml(d[k]) + '"></div>';
        }).join('') +
        numberKeys.map(function (k) {
          return '<div class="list-row" style="padding:4px 0"><div class="list-title" style="font-size:14px">' + escapeHtml(humanKey(k)) + '</div>' +
            '<div style="display:flex;align-items:center;gap:8px">' +
            '<button class="btn btn--secondary btn--sm" data-action="inspector-data-num" data-id="' + w.id + '" data-key="' + escapeHtml(k) + '" data-delta="-1">−</button>' +
            '<strong style="min-width:28px;text-align:center">' + d[k] + '</strong>' +
            '<button class="btn btn--secondary btn--sm" data-action="inspector-data-num" data-id="' + w.id + '" data-key="' + escapeHtml(k) + '" data-delta="1">+</button>' +
            '</div></div>';
        }).join('') +
        checklistKeys.map(function (k) {
          return '<div><div class="list-subtitle" style="margin-bottom:6px">' + escapeHtml(humanKey(k)) + '</div>' +
            d[k].map(function (item, idx) {
              var lbl = item.label || item.text || '';
              return '<div style="display:flex;align-items:center;gap:8px;margin-bottom:6px">' +
                '<button class="btn btn--secondary btn--sm" data-action="inspector-cl-toggle" data-id="' + w.id + '" data-key="' + escapeHtml(k) + '" data-idx="' + idx + '">' + (item.done ? '✓' : '○') + '</button>' +
                '<input class="text-input" style="flex:1" type="text" data-action="inspector-cl-edit" data-id="' + w.id + '" data-key="' + escapeHtml(k) + '" data-idx="' + idx + '" value="' + escapeHtml(lbl) + '">' +
                '<button class="btn btn--secondary btn--sm" data-action="inspector-cl-del" data-id="' + w.id + '" data-key="' + escapeHtml(k) + '" data-idx="' + idx + '">✕</button>' +
                '</div>';
            }).join('') +
            '<div style="display:flex;gap:8px;margin-top:4px">' +
            '<input id="inspector-cl-add-' + escapeHtml(k) + '" class="text-input" style="flex:1" type="text" placeholder="Add item...">' +
            '<button class="btn btn--primary btn--sm" data-action="inspector-cl-add" data-id="' + w.id + '" data-key="' + escapeHtml(k) + '">Add</button>' +
            '</div></div>';
        }).join('') +
        '</div>';
    }

    return renderPushedHeader(w.title, '<button class="nav-text-btn" data-action="open-add-home" data-id="' + w.id + '">Pin</button>') +
      '<main class="app-main app-main--pushed">' +
      '<div class="segmented" style="margin-bottom:10px">' +
      ['small', 'medium', 'large'].map(function (sz) {
        return '<button class="segmented-btn' + (previewSize === sz ? ' is-active' : '') + '" data-action="inspector-preview-size" data-size="' + sz + '">' + sz.charAt(0).toUpperCase() + sz.slice(1) + '</button>';
      }).join('') +
      '</div>' +
      '<div style="' + previewWrapStyle + '">' + renderWidgetCard(w, { noMeta: true, noInspect: true, size: previewSize }) + '</div>' +
      '<div class="section-label">Style & Identity (Free · 0 cr)</div>' +
      '<div class="card stack-sm">' +
      '<div><div class="list-subtitle" style="margin-bottom:4px">Title</div>' +
      '<input class="text-input" type="text" data-action="inspector-title" data-id="' + w.id + '" value="' + escapeHtml(w.title) + '"></div>' +
      '<div><div class="list-subtitle" style="margin-bottom:6px">Surface Theme</div>' +
      '<div style="display:flex;gap:8px;overflow-x:auto;padding:2px 0">' +
      themes.map(function (t) {
        var sel = (w.theme || 'adaptive') === t;
        return '<button data-action="inspector-theme" data-id="' + w.id + '" data-theme="' + t + '" title="' + t + '" style="width:28px;height:28px;min-width:28px;border-radius:50%;background:' + themeHex[t] + ';border:' + (sel ? '2.5px solid #2563EB' : '1px solid rgba(128,128,128,0.4)') + ';cursor:pointer"></button>';
      }).join('') +
      '</div></div>' +
      '<div><div class="list-subtitle" style="margin-bottom:6px">Font Style</div>' +
      '<div class="segmented">' +
      [['system', 'System'], ['rounded', 'Rounded'], ['serif', 'Serif'], ['monospaced', 'Mono']].map(function (pair) {
        return '<button class="segmented-btn' + ((w.fontDesign || 'system') === pair[0] ? ' is-active' : '') + '" data-action="inspector-font-design" data-id="' + w.id + '" data-font="' + pair[0] + '">' + pair[1] + '</button>';
      }).join('') +
      '</div></div></div>' +
      contentEditorHtml +
      '<div class="section-label">Permissions & Safety</div>' +
      '<div class="grouped-list">' +
      '<button class="list-row list-row--interactive" data-action="push-view" data-view="data-sources">' +
      '<div class="list-row-left"><div><div class="list-title">Data Source</div><div class="list-subtitle">' + escapeHtml((w.sources || ['Local']).join(' · ')) + '</div></div></div>' +
      '<div class="list-row-right"><span class="badge badge--green">Connected</span>' + icon('chevron') + '</div></button>' +
      '<div class="list-row"><div class="list-row-left"><div><div class="list-title">External Domain</div><div class="list-subtitle">Allowlist for interactive links & APIs</div></div></div>' +
      '<span class="mono-text">' + escapeHtml(w.externalDomain || 'None') + '</span></div>' +
      '<div class="list-row"><div class="list-row-left"><div><div class="list-title">Confirm Before Write Actions</div><div class="list-subtitle">Tap again safeguard</div></div></div>' +
      '<button class="ios-switch' + (w.confirmWrites !== false ? ' is-on' : '') + '" data-action="inspector-toggle" data-id="' + w.id + '" data-field="confirmWrites" aria-label="Toggle confirm before write actions"></button></div>' +
      '<div class="list-row"><div class="list-row-left"><div><div class="list-title">Location Access</div><div class="list-subtitle">' + (w.locationEnabled ? 'Rounded (~1 km)' : 'Disabled for privacy') + '</div></div></div>' +
      '<button class="ios-switch' + (w.locationEnabled ? ' is-on' : '') + '" data-action="inspector-toggle" data-id="' + w.id + '" data-field="locationEnabled" aria-label="Toggle location access"></button></div>' +
      '</div>' +
      '<div class="section-label">Refresh & Credit Budget</div>' +
      '<div class="card stack-sm">' +
      '<div class="segmented">' +
      '<button class="segmented-btn' + (w.refreshMode === 'local' ? ' is-active' : '') + '" data-action="inspector-refresh-mode" data-id="' + w.id + '" data-mode="local">Free · Local (0 cr)</button>' +
      '<button class="segmented-btn' + (w.refreshMode === 'ai' ? ' is-active' : '') + '" data-action="inspector-refresh-mode" data-id="' + w.id + '" data-mode="ai">AI Summary (1 cr)</button>' +
      '</div>' +
      '<div class="segmented">' +
      ['Auto (iOS)', 'Hourly', 'Manual / Tap'].map(function (c) {
        return '<button class="segmented-btn' + ((w.cadence || 'Auto (iOS)') === c ? ' is-active' : '') + '" data-action="inspector-cadence" data-id="' + w.id + '" data-cadence="' + c + '">' + c + '</button>';
      }).join('') +
      '</div>' +
      '<div class="muted-text">iOS WidgetKit schedules refreshes within system daily budgets (~30–60 min typical). Model: <strong>' + (state.mode === 'byok' ? getActiveProvider().refreshModel : 'Credits · Gemini Flash') + '</strong> · ' + state.dailyCallsUsed + '/' + state.dailyCallCap + ' today</div>' +
      '</div>' +
      '<div class="grouped-list">' +
      '<div class="list-row"><div class="list-row-left"><div><div class="list-title">Show in Widget Picker</div><div class="list-subtitle">Expose in iOS Edit → Add Widget list · ' + (w.onHomeScreen ? 'Detected on Home Screen' : 'Not yet placed via iOS Add Widget') + '</div></div></div>' +
      '<button class="ios-switch' + (w.onHomeScreen ? ' is-on' : '') + '" data-action="inspector-toggle" data-id="' + w.id + '" data-field="onHomeScreen" aria-label="Toggle show in Widget Picker"></button></div>' +
      '<div class="list-row"><div class="list-row-left"><div><div class="list-title">Larger Typography</div><div class="list-subtitle">Boost metric readability</div></div></div>' +
      '<button class="ios-switch' + (w.fontScale === 'large' ? ' is-on' : '') + '" data-action="inspector-toggle-font" data-id="' + w.id + '" aria-label="Toggle larger typography"></button></div>' +
      '<div class="list-row"><div class="list-row-left"><div><div class="list-title">Pause after 7 days inactive</div><div class="list-subtitle">Stops cloud credits if widget isn’t viewed</div></div></div>' +
      '<button class="ios-switch' + (w.pauseInactive7d !== false ? ' is-on' : '') + '" data-action="inspector-toggle" data-id="' + w.id + '" data-field="pauseInactive7d" aria-label="Toggle pause after 7 days inactive"></button></div>' +
      '</div>' +
      '<div class="composer-box">' +
      '<div class="list-title">Fix with AI</div>' +
      '<div class="composer-row">' +
      '<input id="inspector-prompt" class="text-input" type="text" placeholder="Tell AI what to change...">' +
      '<button class="btn btn--primary btn--sm" data-action="inspector-fix-ai" data-id="' + w.id + '">Fix with AI</button>' +
      '</div></div>' +
      '<div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">' +
      '<button class="btn btn--secondary" data-action="open-add-home" data-id="' + w.id + '">Add to Home Screen</button>' +
      '<button class="btn btn--danger" data-action="delete-widget" data-id="' + w.id + '">Delete Widget</button>' +
      '</div></main>';
  }

  function renderDataSourcesView() {
    var nativeHtml = '<div class="section-label">On-Device Native Sources (Private · Zero Server)</div>' +
      '<div class="grouped-list">' + state.nativeSources.map(function (src) {
        return '<div class="list-row">' +
          '<div class="list-row-left"><div class="list-icon ' + (src.enabled ? 'list-icon--green' : 'list-icon--neutral') + '">' + icon('database') + '</div>' +
          '<div><div class="list-title">' + escapeHtml(src.name) + '</div><div class="list-subtitle">' + escapeHtml(src.tech) + '</div></div></div>' +
          '<div class="list-row-right">' +
          '<span class="badge ' + (src.enabled ? 'badge--green' : 'badge--muted') + '">' + (src.enabled ? 'Connected' : 'Off') + '</span>' +
          '<button class="ios-switch' + (src.enabled ? ' is-on' : '') + '" data-action="toggle-native-source" data-id="' + src.id + '" aria-label="Toggle ' + escapeHtml(src.name) + '"></button>' +
          '</div></div>';
      }).join('') + '</div>';

    var tokensHtml = '<div class="section-label">Personal API Tokens (iOS Keychain)</div>' +
      '<div class="grouped-list">' + state.tokenSources.map(function (tok) {
        return '<div class="list-row">' +
          '<div class="list-row-left"><div class="list-icon ' + (tok.enabled ? 'list-icon--green' : 'list-icon--neutral') + '">' + icon('key') + '</div>' +
          '<div><div class="list-title">' + escapeHtml(tok.name) + '</div><div class="list-subtitle">' + escapeHtml(tok.detail) + '</div></div></div>' +
          '<div class="list-row-right">' +
          '<span class="badge ' + (tok.enabled ? 'badge--green' : 'badge--muted') + '">' + (tok.enabled ? 'Connected' : 'Off') + '</span>' +
          '<button class="ios-switch' + (tok.enabled ? ' is-on' : '') + '" data-action="toggle-token-source" data-id="' + tok.id + '" aria-label="Toggle ' + escapeHtml(tok.name) + '"></button>' +
          '</div></div>';
      }).join('') +
      '<button class="list-row list-row--interactive" data-action="open-add-source" data-kind="API Token">' +
      '<div class="list-row-left"><div class="list-icon">' + icon('key') + '</div>' +
      '<div><div class="list-title">Linear / Stripe / Home Assistant</div><div class="list-subtitle">Add Personal Token ›</div></div></div>' +
      '<div class="list-row-right">' + icon('chevron') + '</div></button>' +
      '</div>';

    var mcpHtml = '<div class="section-label">Custom Endpoints & Remote MCP</div>' +
      '<div class="grouped-list">' + state.remoteEndpoints.map(function (ep) {
        var toolsHtml = '';
        if (ep.expanded) {
          toolsHtml = '<div style="padding:12px 14px;background:var(--surface-2);border-bottom:1px solid var(--border)" class="stack-sm">' +
            '<div class="row-between"><span class="badge badge--blue">' + escapeHtml(ep.kind) + '</span>' +
            '<span class="badge ' + (ep.readOnly ? 'badge--green' : 'badge--amber') + '">' + (ep.readOnly ? 'Read-Only Enforced' : 'Read-Write') + '</span></div>' +
            '<div class="muted-text">' + escapeHtml(ep.authHeader) + ' · ' + escapeHtml(ep.tokenMask || 'Bearer Token') + '</div>' +
            (ep.tools && ep.tools.length
              ? '<div><div class="muted-text" style="font-size:12px;font-weight:600">Discovered MCP Tools (' + ep.tools.length + ')</div>' +
                '<div class="mcp-tools-wrap">' + ep.tools.map(function (t) { return '<span class="tool-pill">' + escapeHtml(t) + '</span>'; }).join('') + '</div></div>'
              : '') +
            (ep.testStatus ? '<div class="status-banner status-banner--ok">' + escapeHtml(ep.testStatus) + '</div>' : '') +
            '<div style="display:flex;gap:8px;flex-wrap:wrap">' +
            '<button class="btn btn--secondary btn--sm" data-action="test-saved-mcp" data-id="' + ep.id + '">Test Connection</button>' +
            '<button class="btn btn--outline btn--sm" data-action="toggle-mcp-readonly" data-id="' + ep.id + '">' + (ep.readOnly ? 'Read-Only: ON' : 'Read-Only: OFF') + '</button>' +
            '<button class="btn btn--danger btn--sm" data-action="remove-endpoint" data-id="' + ep.id + '">Remove</button>' +
            '</div></div>';
        }
        return '<div class="list-row">' +
          '<button class="list-row-left" style="text-align:left" data-action="toggle-mcp-expand" data-id="' + ep.id + '">' +
          '<div class="list-icon ' + (ep.enabled ? 'list-icon--green' : 'list-icon--neutral') + '">' + icon('mcp') + '</div>' +
          '<div style="min-width:0"><div class="list-title" style="word-break:break-all">' + escapeHtml(ep.url) + '</div>' +
          '<div class="list-subtitle">' + escapeHtml(ep.kind) + ' · ' + (ep.tools ? ep.tools.length + ' tools' : 'JSON/RSS') + ' · Tap to inspect tools</div></div></button>' +
          '<div class="list-row-right">' +
          '<span class="badge ' + (ep.enabled ? 'badge--green' : 'badge--muted') + '">' + (ep.enabled ? 'Active' : 'Off') + '</span>' +
          '<button class="ios-switch' + (ep.enabled ? ' is-on' : '') + '" data-action="toggle-remote-endpoint" data-id="' + ep.id + '" aria-label="Toggle ' + escapeHtml(ep.url) + '"></button>' +
          '</div></div>' + toolsHtml;
      }).join('') +
      '<button class="list-row list-row--interactive" data-action="open-add-source" data-kind="Remote MCP">' +
      '<div class="list-row-left"><div class="list-icon">' + icon('mcp') + '</div>' +
      '<div><div class="list-title" style="color:var(--accent)">+ Add REST API / RSS / MCP Server</div>' +
      '<div class="list-subtitle">Stateless Streamable HTTP (POST) for fast WidgetKit refreshes — no persistent SSE sockets.</div></div></div>' +
      '<div class="list-row-right">' + icon('chevron') + '</div></button>' +
      '</div>';

    return renderPushedHeader('Data Sources', '<button class="nav-text-btn" data-action="open-add-source" data-kind="API Token">Add</button>') +
      '<main class="app-main app-main--pushed">' + nativeHtml + tokensHtml + mcpHtml +
      '<div class="muted-text" style="text-align:center;padding:4px 8px">All personal tokens and Remote MCP credentials stay securely encrypted on-device in iOS Keychain.</div>' +
      '</main>';
  }

  function renderByokProviderView(params) {
    var p = state.providers.find(function (item) { return item.id === (params && params.providerId); }) || state.providers[0];
    return renderPushedHeader(p.name + ' Key & Models', '<button class="nav-text-btn" data-action="save-provider-key" data-provider="' + p.id + '">Save</button>') +
      '<main class="app-main app-main--pushed">' +
      '<div class="card stack-md">' +
      '<div class="row-between"><div><div class="list-title">API Key (iOS Keychain)</div><div class="list-subtitle">Keychain Secured · Direct to provider</div></div>' +
      '<span class="badge ' + (p.connected && p.apiKey ? 'badge--green' : 'badge--muted') + '">' + (p.connected && p.apiKey ? 'Connected' : 'Not Configured') + '</span></div>' +
      '<div class="composer-row">' +
      '<input id="byok-key-input" class="text-input mono-text" type="' + (state.showKeyPlain ? 'text' : 'password') + '" placeholder="Paste ' + escapeHtml(p.name) + ' API key..." value="' + escapeHtml(p.apiKey) + '">' +
      '<button class="btn btn--secondary btn--sm" data-action="toggle-key-vis">' + (state.showKeyPlain ? 'Hide' : 'Show') + '</button>' +
      '</div>' +
      (p.id === 'custom'
        ? '<div class="stack-sm"><input id="byok-endpoint-input" class="text-input mono-text" type="url" placeholder="HTTPS tunnel or LAN IP (e.g. http://192.168.1.10:11434/v1)" value="' + escapeHtml(p.endpoint || '') + '">' +
          '<div class="muted-text" style="font-size:12px">Local Ollama requires a LAN IP (Local Network permission) or HTTPS/Tailscale URL — localhost refers to the iPhone itself.</div></div>'
        : '') +
      '<div style="display:flex;gap:8px;flex-wrap:wrap">' +
      '<button class="btn btn--outline btn--sm" data-action="fill-demo-key" data-provider="' + p.id + '">Paste Demo Key</button>' +
      '<button class="btn btn--secondary btn--sm" data-action="test-provider-key" data-provider="' + p.id + '">Test Key</button>' +
      '<button class="btn btn--outline btn--sm" data-action="sim-invalid-key" data-provider="' + p.id + '">Simulate 401</button>' +
      '</div>' +
      (p.lastTested ? '<div class="status-banner status-banner--ok">' + escapeHtml(p.lastTested) + '</div>' : '') +
      (p.keyError ? '<div class="status-banner status-banner--err"><strong>Action Needed:</strong> ' + escapeHtml(p.keyError) + '</div>' : '') +
      '</div>' +
      '<div class="section-label">Builder Model (Create & Edit)</div>' +
      '<div class="grouped-list">' + p.builderOptions.map(function (m, idx) {
        var checked = p.builderModel === m;
        return '<button class="list-row list-row--interactive" data-action="pick-builder-model" data-provider="' + p.id + '" data-model="' + escapeHtml(m) + '">' +
          '<div><div class="list-title">' + escapeHtml(m) + (idx === 0 ? ' <span class="badge badge--blue">Recommended</span>' : '') + '</div>' +
          '<div class="list-subtitle">' + (idx === 0 ? 'High intelligence for prompt generation and widget layout logic.' : 'Highest layout accuracy and deepest reasoning.') + '</div></div>' +
          '<span class="radio-dot' + (checked ? ' is-checked' : '') + '"></span></button>';
      }).join('') + '</div>' +
      '<div class="section-label">Refresh & Ask Model (Background)</div>' +
      '<div class="grouped-list">' + p.refreshOptions.map(function (m, idx) {
        var checked = p.refreshModel === m;
        return '<button class="list-row list-row--interactive" data-action="pick-refresh-model" data-provider="' + p.id + '" data-model="' + escapeHtml(m) + '">' +
          '<div><div class="list-title">' + escapeHtml(m) + (idx === 0 ? ' <span class="badge badge--green">Fast & low cost</span>' : '') + '</div>' +
          '<div class="list-subtitle">' + (idx === 0 ? 'Optimized for quick widget background polling and light text.' : 'Cross-provider routing for fallback queries.') + '</div></div>' +
          '<span class="radio-dot' + (checked ? ' is-checked' : '') + '"></span></button>';
      }).join('') + '</div>' +
      '<div class="muted-text" style="text-align:center">BYOK is 100% free. Keys stay in Apple Keychain and never leave your device except to your chosen provider.</div>' +
      '<div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">' +
      '<button class="btn btn--primary" data-action="save-provider-key" data-provider="' + p.id + '">Save to Keychain</button>' +
      '<button class="btn btn--danger" data-action="remove-provider-key" data-provider="' + p.id + '">Remove Key</button>' +
      '</div></main>';
  }

  function renderLedgerView() {
    var items = state.ledger.filter(function (item) {
      if (state.ledgerFilter === 'all') return true;
      if (state.ledgerFilter === 'grants') return item.delta > 0;
      return item.delta <= 0;
    });

    var days = [
      { d: 'Mon', local: 82, ai: 18 },
      { d: 'Tue', local: 88, ai: 12 },
      { d: 'Wed', local: 78, ai: 22 },
      { d: 'Thu', local: 90, ai: 10 },
      { d: 'Fri', local: 85, ai: 15 },
      { d: 'Sat', local: 92, ai: 8 },
      { d: 'Sun', local: 84, ai: 16 }
    ];

    var efficiencyHtml = '<div class="card stack-sm">' +
      '<div class="row-between"><div class="list-title">7-Day Refresh Efficiency</div><span class="badge badge--green">84% Free · Local (0 cr)</span></div>' +
      '<div class="efficiency-chart">' + days.map(function (col) {
        return '<div class="eff-col"><div class="eff-bar-track">' +
          '<div class="eff-seg-local" style="height:' + col.local + '%"></div>' +
          '<div class="eff-seg-ai" style="height:' + col.ai + '%"></div>' +
          '</div><span class="eff-day">' + col.d + '</span></div>';
      }).join('') + '</div>' +
      '<div class="muted-text" style="font-size:12px">BYOK Est. Spend This Month: <strong>$0.14 (Local token estimate)</strong></div>' +
      '</div>';

    var byWidgetHtml = '<div class="section-label">Usage by Widget</div>' +
      '<div class="grouped-list">' + state.widgets.map(function (w) {
        var initials = w.title.split(' ').map(function (s) { return s[0]; }).join('').slice(0, 2).toUpperCase();
        var isAi = w.refreshMode === 'ai';
        return '<div class="list-row"><div class="list-row-left">' +
          '<div class="avatar-initials" style="background:' + (isAi ? 'var(--accent-soft);color:var(--accent)' : 'var(--green-soft);color:var(--green)') + '">' + escapeHtml(initials) + '</div>' +
          '<div><div class="list-title">' + escapeHtml(w.title) + '</div>' +
          '<div class="list-subtitle">' + (isAi ? state.dailyCallsUsed + '/' + state.dailyCallCap + ' calls · ' + state.dailyCallsUsed + ' cr today' : '0 cr · Free · Local') + '</div></div></div>' +
          '<span class="badge ' + (isAi ? 'badge--blue' : 'badge--green') + '">' + (isAi ? state.dailyCallsUsed + ' cr' : 'Local') + '</span></div>';
      }).join('') + '</div>';

    return renderPushedHeader('Usage & Credits', '<button class="nav-text-btn" data-action="open-paywall">Top Up</button>') +
      '<main class="app-main app-main--pushed">' +
      '<div class="card row-between"><div><div style="font-size:28px;font-weight:800">' + state.credits + ' Credits Left</div>' +
      '<div class="muted-text">50 free starter credits included · Never expire</div></div>' +
      '<button class="btn btn--primary btn--sm" data-action="open-paywall">Top Up</button></div>' +
      efficiencyHtml +
      byWidgetHtml +
      '<div class="section-label">Recent Activity Ledger</div>' +
      '<div class="chip-row">' +
      [['all', 'All'], ['spends', 'Spends & BYOK'], ['grants', 'Purchases & Bonuses']].map(function (f) {
        return '<button class="chip' + (state.ledgerFilter === f[0] ? ' is-active' : '') + '" data-action="set-ledger-filter" data-filter="' + f[0] + '">' + f[1] + '</button>';
      }).join('') +
      '</div>' +
      '<div class="grouped-list">' + items.map(function (entry) {
        var pos = entry.delta > 0;
        var label = entry.delta === 0 ? 'BYOK ($0)' : ((pos ? '+' : '') + entry.delta + ' cr');
        return '<div class="list-row"><div class="list-row-left"><div><div class="list-title">' + escapeHtml(entry.title) + '</div>' +
          '<div class="list-subtitle">' + escapeHtml(entry.meta) + '</div></div></div>' +
          '<span class="badge ' + (pos ? 'badge--green' : (entry.delta === 0 ? 'badge--blue' : 'badge--muted')) + '">' + label + '</span></div>';
      }).join('') + '</div>' +
      '</main>';
  }

  function renderHomeScreenPreviewView() {
    var hp = state.homePreview;
    var selected = getWidget(hp.selectedWidgetId) || state.widgets[0];
    var pickle = state.widgets.find(function (w) { return w.kind === 'pickleball'; }) || selected;
    var water = state.widgets.find(function (w) { return w.kind === 'water'; }) || selected;
    var launch = state.widgets.find(function (w) { return w.kind === 'launch'; }) || selected;

    var pickerHtml = hp.pickerOpen
      ? '<div class="card stack-sm"><div class="row-between"><div class="list-title">iOS Edit Widget → Choose Picker</div><button class="nav-text-btn" style="min-height:34px" data-action="toggle-widget-picker">Done</button></div>' +
        '<div class="grouped-list">' + state.widgets.map(function (w) {
          var active = selected && selected.id === w.id;
          return '<button class="list-row list-row--interactive" data-action="pick-homescreen-widget" data-id="' + w.id + '">' +
            '<div><div class="list-title">' + escapeHtml(w.title) + '</div><div class="list-subtitle">' + escapeHtml((w.sources || ['Local']).join(' · ')) + '</div></div>' +
            '<span class="radio-dot' + (active ? ' is-checked' : '') + '"></span></button>';
        }).join('') + '</div></div>'
      : '';

    return renderPushedHeader('Home Screen & Surfaces', '<button class="nav-text-btn" data-action="toggle-widget-picker">Edit Widget</button>') +
      '<main class="app-main app-main--pushed">' +
      '<div class="segmented">' +
      ['default', 'dark', 'tinted'].map(function (sf) {
        return '<button class="segmented-btn' + (hp.surface === sf ? ' is-active' : '') + '" data-action="set-home-surface" data-surface="' + sf + '">' + sf.charAt(0).toUpperCase() + sf.slice(1) + '</button>';
      }).join('') +
      '</div>' +
      pickerHtml +
      '<div class="homescreen-stage" data-surface="' + hp.surface + '">' +
      '<div class="row-between"><span style="font-size:12px;font-weight:700">iPhone Home Screen Sizes</span><span class="badge badge--green">WidgetKit Live · ' + hp.surface.toUpperCase() + '</span></div>' +
      '<div class="small-pair-grid">' +
      (pickle ? renderWidgetCard(pickle, { noMeta: true, noInspect: true, surface: hp.surface, size: 'small' }) : '') +
      (water ? renderWidgetCard(water, { noMeta: true, noInspect: true, surface: hp.surface, size: 'small' }) : '') +
      '</div>' +
      (selected ? renderWidgetCard(selected, { noMeta: true, noInspect: true, surface: hp.surface }) : '') +
      (launch ? renderWidgetCard(launch, { noMeta: true, noInspect: true, surface: hp.surface, size: 'large' }) : '') +
      '<div class="muted-text" style="text-align:center;font-size:12px">iPhone supports Small (2×2), Medium (4×2), and Large (4×4) · Extra Large is iPad-only</div>' +
      '<div class="section-label" style="margin-top:4px">Lock Screen & StandBy (Always-On)</div>' +
      '<div class="lock-accessory-row">' +
      '<div class="lock-pill"><strong>In 24m</strong><span>Budget review</span></div>' +
      '<div class="lock-pill"><strong>31d</strong><span>Launch goal</span></div>' +
      '<div class="lock-pill"><strong>6/8</strong><span>Water cups</span></div>' +
      '</div>' +
      '<div class="standby-dock">' +
      '<div><div style="font-size:11px;color:#94A3B8">STANDBY AMBIENT VIEW</div><div style="font-size:18px;font-weight:700">Budget review</div><div style="font-size:12px;color:#60A5FA">In 24m · Cedar</div></div>' +
      '<div style="text-align:right"><div style="font-size:28px;font-weight:800;color:#D9F99D">4 : 2</div><div style="font-size:12px;color:#94A3B8">Pickleball · 67%</div></div>' +
      '</div>' +
      '</div>' +
      '</main>';
  }

  function renderErrorStatesView() {
    return renderPushedHeader('Widget States & Errors') +
      '<main class="app-main app-main--pushed">' +
      '<p class="muted-text" style="margin:0">Every error keeps your last cached widget visible and offers one-tap recovery:</p>' +
      '<div class="card stack-sm">' +
      '<div class="row-between"><div class="list-title">No Widgets Yet</div><span class="badge badge--muted">Empty State</span></div>' +
      '<div class="muted-text">Create your first custom widget or explore starter templates.</div>' +
      '<div style="display:flex;gap:8px;flex-wrap:wrap">' +
      '<button class="btn btn--primary btn--sm" data-action="new-blank-studio">Create New Widget</button>' +
      '<button class="btn btn--secondary btn--sm" data-action="go-gallery-local">Browse Offline Templates</button>' +
      '</div></div>' +
      '<div class="card stack-sm">' +
      '<div class="row-between"><div class="list-title">GitHub API · Rate limit 429</div><span class="badge badge--amber">Action Needed</span></div>' +
      '<div class="muted-text">Couldn\'t update · GitHub API returned status 429 Too Many Requests.</div>' +
      '<div style="display:flex;gap:8px;flex-wrap:wrap">' +
      '<button class="btn btn--primary btn--sm" data-action="sim-retry-429">Retry</button>' +
      '<button class="btn btn--secondary btn--sm" data-action="open-widget-in-studio" data-id="w-meeting">Fix in Studio</button>' +
      '</div></div>' +
      '<div class="card stack-sm">' +
      '<div class="row-between"><div class="list-title">Paused · 7d Inactivity</div><span class="badge badge--muted">Battery Safe</span></div>' +
      '<div class="muted-text">Open app to resume background updates — iOS pauses background polling after 7 days of inactivity to preserve battery.</div>' +
      '<button class="btn btn--secondary btn--sm" data-action="sim-resume-7d">Resume Now</button>' +
      '</div>' +
      '<div class="card stack-sm">' +
      '<div class="row-between"><div class="list-title">Daily Limit · 20/20 Used</div><span class="badge badge--amber">0 credits left</span></div>' +
      '<div class="muted-text">You have reached your daily AI refresh cap and run out of credits.</div>' +
      '<div style="display:flex;gap:8px;flex-wrap:wrap">' +
      '<button class="btn btn--primary btn--sm" data-action="sim-zero-credits">Buy Credits</button>' +
      '<button class="btn btn--secondary btn--sm" data-action="set-ai-mode-and-toast" data-mode="byok">Use Free BYOK</button>' +
      '</div></div>' +
      '<div class="card stack-sm">' +
      '<div class="row-between"><div class="list-title">No AI Credits or Key Configured</div><span class="badge badge--red">Auth Required · Keychain</span></div>' +
      '<div class="muted-text">Add an API key in Keychain or top up credits to ask AI questions.</div>' +
      '<div style="display:flex;gap:8px;flex-wrap:wrap">' +
      '<button class="btn btn--primary btn--sm" data-action="open-paywall">Top Up Credits</button>' +
      '<button class="btn btn--secondary btn--sm" data-action="open-provider" data-provider="anthropic">Add Free Key</button>' +
      '</div></div>' +
      '</main>';
  }

  /* ==================== MODAL SHEETS ==================== */

  function renderSheet() {
    var sheet = state.activeSheet;
    if (!sheet) return '';
    var title = '';
    var rightBtn = '<button class="nav-text-btn" data-action="close-sheet">Done</button>';
    var body = '';

    if (sheet.type === 'paywall') {
      var sel = state.selectedPackId || 'pack-1200';
      var selPack = PACKS.find(function (p) { return p.id === sel; }) || PACKS[1];
      title = 'Buy AI Credits';
      body = '<div class="row-between"><span class="badge badge--green">No Subscriptions · Credits Never Expire</span></div>' +
        '<div class="card" style="background:var(--surface-2)"><div style="font-size:20px;font-weight:800">' + state.credits + ' Credits Remaining</div>' +
        '<div class="muted-text">Includes 50 free starter credits on install</div></div>' +
        '<div class="stack-sm">' + PACKS.map(function (pk) {
          return '<button class="pack-card' + (sel === pk.id ? ' is-selected' : '') + '" data-action="select-pack" data-pack="' + pk.id + '">' +
            '<div><div style="display:flex;align-items:center;gap:8px"><strong>' + pk.credits.toLocaleString() + ' Credits</strong>' +
            (pk.badge ? '<span class="badge badge--blue">' + pk.badge + '</span>' : '') +
            '</div><div class="muted-text">' + escapeHtml(pk.label) + '</div></div>' +
            '<strong style="font-size:17px">' + pk.price + '</strong></button>';
        }).join('') + '</div>' +
        '<div class="card" style="background:var(--surface-2);font-size:13px">' +
        '<div><strong>Credit Usage Breakdown</strong></div>' +
        '<div>• ~5 credits to build or edit a widget</div>' +
        '<div>• 1 credit per AI refresh or Ask question</div>' +
        '<div>• 0 credits for Free · Local & API-only widgets</div></div>' +
        '<button class="btn btn--primary btn-full" data-action="confirm-purchase">Purchase ' + selPack.credits.toLocaleString() + ' Credits · ' + selPack.price + '</button>' +
        '<button class="btn btn--outline btn-full" data-action="paywall-switch-byok">Have your own API key? BYOK is 100% free forever · Switch →</button>' +
        '<div class="muted-text" style="font-size:11px;text-align:center">Payment charged to Apple ID account at confirmation. Consumable credits never expire and do not renew automatically.</div>';
    } else if (sheet.type === 'ask-ai') {
      var w = getWidget(sheet.params && sheet.params.widgetId);
      title = 'Ask Widget · ' + (w ? w.title : 'Widget');
      var msgs = (w && state.askHistory[w.id]) || [];
      body = '<div class="row-between"><span class="badge badge--blue">' +
        (state.mode === 'byok' ? 'Free with BYOK · ' + getActiveProvider().refreshModel : 'Credits · 1 cr/question · Gemini Flash') +
        '</span><span class="muted-text" style="font-size:12px">' + state.credits + ' left</span></div>' +
        (w ? '<div class="card" style="background:var(--surface-2)"><div class="list-title">' + escapeHtml(w.title) + '</div>' +
        '<div class="list-subtitle">' + escapeHtml(w.kind === 'meeting' ? 'In 24m · Budget review · Cedar + video · Bring Q1 numbers' : ('Context attached: ' + w.title)) + '</div></div>' : '') +
        '<div class="ask-bubble-list" id="ask-bubble-list">' +
        msgs.map(function (m) {
          return '<div class="ask-bubble ' + (m.role === 'user' ? 'ask-bubble--user' : 'ask-bubble--ai') + '" style="white-space:pre-line">' + escapeHtml(m.text) + '</div>';
        }).join('') +
        '</div>' +
        '<div class="chip-row">' +
        '<button class="chip" data-action="ask-chip" data-text="Summarize risks for this meeting">Summarize risks</button>' +
        '<button class="chip" data-action="ask-chip" data-text="Draft Slack update">Draft Slack update</button>' +
        '<button class="chip" data-action="ask-chip" data-text="Prep 3 questions to ask">Prep 3 questions</button>' +
        '<button class="chip" data-action="ask-refresh-now" data-id="' + (w ? w.id : '') + '">Refresh now</button>' +
        '</div>' +
        '<div class="stack-sm">' +
        '<textarea id="ask-input" class="text-area" maxlength="500" rows="2" placeholder="What numbers should I open before joining?"></textarea>' +
        '<div class="row-between">' +
        '<span id="ask-char-count" class="muted-text" style="font-size:12px">0 / 500 · Context attached: ' + escapeHtml(w ? w.title : 'Widget') + '</span>' +
        '<button id="ask-send-btn" class="btn btn--primary btn--sm" data-action="submit-ask" data-id="' + (w ? w.id : '') + '" disabled>Ask AI</button>' +
        '</div></div>';
    } else if (sheet.type === 'add-to-home') {
      var target = getWidget(sheet.params && sheet.params.widgetId);
      var ath = state.addToHome;
      title = 'Add to Home Screen';
      body = '<div class="mini-homescreen">' +
        '<div class="row-between"><span class="badge badge--green">LIVE PREVIEW · Ready</span><span class="muted-text" style="font-size:12px">AIWidgetMaker</span></div>' +
        (target ? renderWidgetCard(target, { noMeta: true, noInspect: true, size: ath.size, surface: ath.surface }) : '') +
        '<div class="app-icon-row">' +
        '<div class="fake-app-icon"><div class="fake-icon-tile" style="background:#2563EB">S</div><span>Safari</span></div>' +
        '<div class="fake-app-icon"><div class="fake-icon-tile" style="background:#16A34A">M</div><span>Messages</span></div>' +
        '<div class="fake-app-icon"><div class="fake-icon-tile" style="background:#EC4899">P</div><span>Photos</span></div>' +
        '<div class="fake-app-icon"><div class="fake-icon-tile" style="background:#DC2626">♪</div><span>Music</span></div>' +
        '</div></div>' +
        '<div class="segmented">' +
        [['small', 'Small 2×2'], ['medium', 'Medium 4×2'], ['large', 'Large 4×4']].map(function (sz) {
          return '<button class="segmented-btn' + (ath.size === sz[0] ? ' is-active' : '') + '" data-action="ath-size" data-size="' + sz[0] + '">' + sz[1] + '</button>';
        }).join('') +
        '</div>' +
        '<div class="segmented">' +
        [['default', 'Standard'], ['dark', 'Dark'], ['tinted', 'Tinted']].map(function (sf) {
          return '<button class="segmented-btn' + (ath.surface === sf[0] ? ' is-active' : '') + '" data-action="ath-surface" data-surface="' + sf[0] + '">' + sf[1] + '</button>';
        }).join('') +
        '</div>' +
        '<div class="section-label">3-Step iOS Setup</div>' +
        '<div class="grouped-list">' +
        '<div class="list-row"><div class="list-title">1. Touch & hold your Home Screen, then tap Edit → Add Widget</div></div>' +
        '<div class="list-row"><div class="list-title">2. Choose AIWidgetMaker and pick ' + (ath.size.charAt(0).toUpperCase() + ath.size.slice(1)) + '</div></div>' +
        '<div class="list-row"><div class="list-title">3. Tap the widget and select "' + escapeHtml(target ? target.title : 'Widget') + '"</div></div>' +
        '</div>' +
        '<div class="tip-callout"><strong>Face ID Tip:</strong> If AIWidgetMaker doesn\'t appear in Add Widget, long-press the app icon and tap <em>"Don\'t Require Face ID"</em>.</div>' +
        '<button class="btn btn--primary btn-full" data-action="copy-widget-name" data-name="' + escapeHtml(target ? target.title : 'Widget') + '">Copy Widget Name & Open Inspector</button>';
    } else if (sheet.type === 'privacy-consent') {
      title = 'AI Data & Privacy';
      body = '<div class="muted-text">AIWidgetMaker is engineered with strict client-side privacy controls. Review how your widget data and prompts are handled below.</div>' +
        '<div class="card stack-sm"><div class="row-between"><div class="list-title">Credits Mode (Hosted API)</div><span class="badge badge--blue">Proxied</span></div>' +
        '<div class="muted-text">Prompts and approved widget data route through AIWidgetMaker\'s stateless proxy to Anthropic or Google AI. Never stored or used for model training.</div></div>' +
        '<div class="card stack-sm"><div class="row-between"><div class="list-title">BYOK Mode (Your Own Key)</div><span class="badge badge--green">Secure</span></div>' +
        '<div class="muted-text">Prompts go directly from your iPhone to your chosen provider (Anthropic, OpenAI, Google, or local server) using your Keychain key.</div></div>' +
        '<div class="card stack-sm"><div class="list-title">Never Sent Without Consent</div>' +
        '<div class="muted-text">• iOS Keychain credentials & Remote MCP bearer tokens<br>• Unlinked Calendar or Health data<br>• Free · Local offline widgets</div></div>' +
        '<button class="btn btn--primary btn-full" data-action="accept-privacy-consent">I Understand & Continue</button>' +
        '<button class="btn btn--secondary btn-full" data-action="close-sheet">Stay Offline (Templates Only)</button>' +
        '<div class="muted-text" style="font-size:11px;text-align:center">App Store Guideline 5.1.2(i) Compliant Data Disclosure.</div>';
    } else if (sheet.type === 'widget-access') {
      var sourceName = (sheet.params && sheet.params.sourceName) || 'Apple Calendar (EventKit)';
      title = 'Allow Widget Access';
      rightBtn = '<button class="nav-text-btn" data-action="close-sheet">Cancel</button>';
      body = '<div class="card stack-sm"><div class="list-title">Requested Permissions</div>' +
        '<div class="muted-text">• <strong>' + escapeHtml(sourceName) + '</strong> — Read-only sync<br>• <strong>External Domain:</strong> ' + (sourceName.indexOf('MCP') !== -1 ? 'mcp.myserver.dev (Read-Only MCP)' : 'meet.google.com (opens via app)') + '<br>• <strong>Background AI Summary:</strong> 1 credit/refresh · pauses after 7d inactive</div></div>' +
        '<div class="tip-callout">Write actions (like deleting or sending messages) always require <strong>Tap again</strong> confirmation.</div>' +
        '<button class="btn btn--green btn-full" data-action="grant-widget-access" data-source="' + escapeHtml(sourceName) + '">Allow & Activate Widget</button>' +
        '<button class="btn btn--secondary btn-full" data-action="close-sheet">Keep Paused</button>';
    } else if (sheet.type === 'add-source') {
      var f = state.addSourceForm;
      title = 'Add Data Source';
      rightBtn = '<div style="display:flex;gap:10px">' +
        '<button class="nav-text-btn" style="color:var(--muted)" data-action="close-sheet">Cancel</button>' +
        '<button class="nav-text-btn" data-action="submit-add-source">Save</button>' +
        '</div>';
      body = '<div class="segmented">' +
        ['API Token', 'REST / RSS', 'Remote MCP'].map(function (tab) {
          return '<button class="segmented-btn' + (f.kind === tab ? ' is-active' : '') + '" data-action="add-src-tab" data-kind="' + tab + '">' + tab + '</button>';
        }).join('') +
        '</div>' +
        '<div class="card stack-sm">' +
        '<label class="muted-text" for="src-label-input">Label</label>' +
        '<input id="src-label-input" class="text-input" type="text" value="' + escapeHtml(f.label) + '">' +
        '<label class="muted-text" for="src-url-input">Endpoint URL</label>' +
        '<input id="src-url-input" class="text-input mono-text" type="url" value="' + escapeHtml(f.url) + '">' +
        '<label class="muted-text" for="src-auth-input">Auth Header</label>' +
        '<input id="src-auth-input" class="text-input mono-text" type="text" value="' + escapeHtml(f.authHeader) + '">' +
        '<label class="muted-text" for="src-token-input">Keychain Token</label>' +
        '<input id="src-token-input" class="text-input mono-text" type="text" value="' + escapeHtml(f.token) + '">' +
        '</div>' +
        '<div class="card row-between">' +
        '<div><div class="list-title">Read-Only (Recommended)</div><div class="list-subtitle">' + (f.kind === 'Remote MCP' ? 'Blocks mutating MCP tools from widgets' : 'Blocks POST/PUT/DELETE from widgets') + '</div></div>' +
        '<button class="ios-switch' + (f.readOnly ? ' is-on' : '') + '" data-action="toggle-add-src-readonly" aria-label="Toggle Read-Only safeguard"></button>' +
        '</div>' +
        '<button class="btn btn--outline btn-full" data-action="test-endpoint-sheet">⚡ Test Endpoint</button>' +
        (f.testResult ? '<div class="status-banner status-banner--ok">' + escapeHtml(f.testResult) + '</div>' : '') +
        '<div class="muted-text" style="font-size:11px;text-align:center">Credentials are saved locally in iOS Keychain.</div>';
    } else if (sheet.type === 'widget-settings') {
      var sw = getWidget(sheet.params && sheet.params.widgetId);
      title = (sw ? sw.title : 'Widget') + ' Settings';
      rightBtn = '<button class="nav-text-btn" data-action="close-sheet">Done</button>';
      if (sw) {
        body = '<div class="section-label">Permissions & Safety</div>' +
          '<div class="grouped-list">' +
          '<button class="list-row list-row--interactive" data-action="widget-settings-sources">' +
          '<div class="list-row-left"><div><div class="list-title">Data Source</div><div class="list-subtitle">' + escapeHtml((sw.sources || ['Local']).join(' · ')) + '</div></div></div>' +
          '<div class="list-row-right"><span class="badge badge--green">Connected</span>' + icon('chevron') + '</div></button>' +
          '<div class="list-row"><div class="list-row-left"><div><div class="list-title">External Domain</div><div class="list-subtitle">Allowlist for interactive links & APIs</div></div></div>' +
          '<span class="mono-text">' + escapeHtml(sw.externalDomain || 'None') + '</span></div>' +
          '<div class="list-row"><div class="list-row-left"><div><div class="list-title">Confirm Before Write Actions</div><div class="list-subtitle">Tap again safeguard</div></div></div>' +
          '<button class="ios-switch' + (sw.confirmWrites !== false ? ' is-on' : '') + '" data-action="inspector-toggle" data-id="' + sw.id + '" data-field="confirmWrites" aria-label="Toggle confirm before write actions"></button></div>' +
          '<div class="list-row"><div class="list-row-left"><div><div class="list-title">Location Access</div><div class="list-subtitle">' + (sw.locationEnabled ? 'Rounded (~1 km)' : 'Disabled for privacy') + '</div></div></div>' +
          '<button class="ios-switch' + (sw.locationEnabled ? ' is-on' : '') + '" data-action="inspector-toggle" data-id="' + sw.id + '" data-field="locationEnabled" aria-label="Toggle location access"></button></div>' +
          '</div>' +
          '<div class="section-label">Refresh & Credit Budget</div>' +
          '<div class="card stack-sm">' +
          '<div class="segmented">' +
          '<button class="segmented-btn' + (sw.refreshMode === 'local' ? ' is-active' : '') + '" data-action="inspector-refresh-mode" data-id="' + sw.id + '" data-mode="local">Free · Local (0 cr)</button>' +
          '<button class="segmented-btn' + (sw.refreshMode === 'ai' ? ' is-active' : '') + '" data-action="inspector-refresh-mode" data-id="' + sw.id + '" data-mode="ai">AI Summary (1 cr)</button>' +
          '</div>' +
          '<div class="segmented">' +
          ['Auto (iOS)', 'Hourly', 'Manual / Tap'].map(function (c) {
            return '<button class="segmented-btn' + ((sw.cadence || 'Auto (iOS)') === c ? ' is-active' : '') + '" data-action="inspector-cadence" data-id="' + sw.id + '" data-cadence="' + c + '">' + c + '</button>';
          }).join('') +
          '</div>' +
          '<div class="muted-text">iOS WidgetKit schedules refreshes within system daily budgets (~30–60 min typical). Model: <strong>' + (state.mode === 'byok' ? getActiveProvider().refreshModel : 'Credits · Gemini Flash') + '</strong> · ' + state.dailyCallsUsed + '/' + state.dailyCallCap + ' today</div>' +
          '</div>' +
          '<div class="grouped-list">' +
          '<div class="list-row"><div class="list-row-left"><div><div class="list-title">Show in Widget Picker</div><div class="list-subtitle">Expose in iOS Edit → Add Widget list · ' + (sw.onHomeScreen ? 'Detected on Home Screen' : 'Not yet placed via iOS Add Widget') + '</div></div></div>' +
          '<button class="ios-switch' + (sw.onHomeScreen ? ' is-on' : '') + '" data-action="inspector-toggle" data-id="' + sw.id + '" data-field="onHomeScreen" aria-label="Toggle show in Widget Picker"></button></div>' +
          '<div class="list-row"><div class="list-row-left"><div><div class="list-title">Larger Typography</div><div class="list-subtitle">Boost metric readability</div></div></div>' +
          '<button class="ios-switch' + (sw.fontScale === 'large' ? ' is-on' : '') + '" data-action="inspector-toggle-font" data-id="' + sw.id + '" aria-label="Toggle larger typography"></button></div>' +
          '<div class="list-row"><div class="list-row-left"><div><div class="list-title">Pause after 7 days inactive</div><div class="list-subtitle">Stops cloud credits if widget isn’t viewed</div></div></div>' +
          '<button class="ios-switch' + (sw.pauseInactive7d !== false ? ' is-on' : '') + '" data-action="inspector-toggle" data-id="' + sw.id + '" data-field="pauseInactive7d" aria-label="Toggle pause after 7 days inactive"></button></div>' +
          '</div>' +
          '<div style="display:grid;grid-template-columns:1fr 1fr;gap:10px">' +
          '<button class="btn btn--secondary" data-action="open-add-home" data-id="' + sw.id + '">Add to Home Screen</button>' +
          '<button class="btn btn--danger" data-action="delete-widget" data-id="' + sw.id + '">Delete Widget</button>' +
          '</div>';
      }
    }

    return '<div class="sheet-backdrop" data-action="backdrop-close">' +
      '<div class="sheet-panel" role="dialog" aria-modal="true">' +
      '<div class="sheet-grabber"></div>' +
      '<div class="sheet-header"><h2 class="sheet-title">' + escapeHtml(title) + '</h2>' + rightBtn + '</div>' +
      '<div class="sheet-body">' + body + '</div>' +
      '</div></div>';
  }

  function getWidgetMiniBadge(w) {
    if (w.kind === 'meeting') return { text: '24m', style: 'background:#1D4ED8;color:#FFFFFF;' };
    if (w.kind === 'launch') return { text: '31d', style: 'background:#9F1239;color:#FFFFFF;' };
    if (w.kind === 'pickleball') return { text: (w.data.wins || 0) + ':' + (w.data.losses || 0), style: 'background:#D9F99D;color:#1A2E05;border:1px solid rgba(26,46,5,0.15);' };
    if (w.kind === 'water') return { text: (w.data.cups || 0) + '/' + (w.data.goal || 8), style: 'background:var(--accent-soft);color:var(--accent);' };
    return { text: w.title.slice(0, 2).toUpperCase(), style: 'background:var(--accent-soft);color:var(--accent);' };
  }

  function getWidgetMiniSub(w) {
    if (w.kind === 'meeting') return w.data.meetingTitle;
    if (w.kind === 'launch') {
      var left = (w.data.tasks || []).filter(function (t) { return !t.done; }).length;
      return left + ' task' + (left === 1 ? '' : 's') + ' left';
    }
    if (w.kind === 'pickleball') {
      var tot = (w.data.wins || 0) + (w.data.losses || 0);
      var pct = tot > 0 ? Math.round(((w.data.wins || 0) / tot) * 100) : 0;
      return pct + '% won';
    }
    if (w.kind === 'water') return (w.data.cups || 0) + ' of ' + (w.data.goal || 8) + ' cups';
    return (w.sources || ['Local']).join(' · ');
  }

  function renderSidebarWidgetsHtml() {
    var q = (state.sidebarSearch || '').trim().toLowerCase();
    var list = state.widgets.filter(function (w) {
      return !q || w.title.toLowerCase().indexOf(q) !== -1 || getWidgetMiniSub(w).toLowerCase().indexOf(q) !== -1;
    });
    if (list.length === 0) {
      return '<div class="muted-text" style="padding:8px 10px;font-size:13px">No widgets match "' + escapeHtml(state.sidebarSearch) + '"</div>';
    }
    return list.map(function (w) {
      var active = state.navStack.length === 0 && state.activeView === 'studio' && state.studio.draftWidgetId === w.id;
      var badge = getWidgetMiniBadge(w);
      return '<button class="sidebar-nav-btn' + (active ? ' is-active' : '') + '" data-action="open-widget-in-studio" data-id="' + w.id + '">' +
        '<div class="sidebar-nav-left">' +
        '<span class="sidebar-widget-badge" style="' + badge.style + '">' + escapeHtml(badge.text) + '</span>' +
        '<div style="min-width:0"><div class="sidebar-label">' + escapeHtml(w.title) + '</div>' +
        '<div class="sidebar-sub">' + escapeHtml(getWidgetMiniSub(w)) + '</div></div></div>' +
        '</button>';
    }).join('');
  }

  function renderSidebar() {
    if (!state.sidebarOpen) return '';
    var isNewStudio = state.navStack.length === 0 && state.activeView === 'studio' && !state.studio.draftWidgetId;
    var isWidgets = state.navStack.length === 0 && state.activeView === 'widgets';
    var isGallery = state.navStack.length === 0 && state.activeView === 'gallery';
    var isSettings = state.navStack.length === 0 && state.activeView === 'settings';
    var themeLbl = state.appearance.charAt(0).toUpperCase() + state.appearance.slice(1);
    var modeLbl = state.mode === 'byok' ? 'BYOK Free' : (state.credits + ' Credits');

    return '<div class="sidebar-backdrop" data-action="sidebar-backdrop">' +
      '<aside class="sidebar-drawer" role="dialog" aria-modal="true" aria-label="App Navigation">' +
      '<div class="sidebar-top">' +
      '<div class="search-wrap" style="flex:1">' + icon('search') +
      '<input id="sidebar-search" class="search-input sidebar-search-input" type="search" placeholder="Search widgets..." value="' + escapeHtml(state.sidebarSearch) + '">' +
      '</div>' +
      '<button class="nav-icon-btn" data-action="close-sidebar" aria-label="Close sidebar">✕</button>' +
      '</div>' +
      '<div class="sidebar-scroll">' +
      '<div class="sidebar-group">' +
      '<button class="sidebar-nav-btn' + (isNewStudio ? ' is-active' : '') + '" data-action="new-blank-studio">' +
      '<div class="sidebar-nav-left"><span class="sidebar-nav-icon">' + icon('create') + '</span><span class="sidebar-label">New Widget</span></div>' +
      '</button>' +
      '<button class="sidebar-nav-btn' + (isWidgets ? ' is-active' : '') + '" data-action="go-view" data-view="widgets">' +
      '<div class="sidebar-nav-left"><span class="sidebar-nav-icon">' + icon('widgets') + '</span><span class="sidebar-label">My Widgets</span></div>' +
      '<span class="badge badge--muted">' + state.widgets.length + '</span>' +
      '</button>' +
      '<button class="sidebar-nav-btn' + (isGallery ? ' is-active' : '') + '" data-action="go-view" data-view="gallery">' +
      '<div class="sidebar-nav-left"><span class="sidebar-nav-icon">' + icon('gallery') + '</span><span class="sidebar-label">Template Gallery</span></div>' +
      '</button>' +
      '</div>' +
      '<div class="sidebar-group">' +
      '<div class="sidebar-section-title">My Widgets</div>' +
      '<div id="sidebar-widget-list" class="sidebar-group">' + renderSidebarWidgetsHtml() + '</div>' +
      '</div>' +
      '<div class="sidebar-group">' +
      '<div class="sidebar-section-title">Surfaces & Data</div>' +
      '<button class="sidebar-nav-btn" data-action="sidebar-push" data-view="homescreen-preview">' +
      '<div class="sidebar-nav-left"><span class="sidebar-nav-icon">' + icon('phone') + '</span><span class="sidebar-label">Home Screen Preview</span></div>' + icon('chevron') +
      '</button>' +
      '<button class="sidebar-nav-btn" data-action="sidebar-push" data-view="data-sources">' +
      '<div class="sidebar-nav-left"><span class="sidebar-nav-icon">' + icon('mcp') + '</span>' +
      '<div style="min-width:0"><div class="sidebar-label">Data Sources & Remote MCP</div><div class="sidebar-sub">' + countConnectedSources() + ' connected</div></div></div>' + icon('chevron') +
      '</button>' +
      '<button class="sidebar-nav-btn" data-action="sidebar-push" data-view="error-states">' +
      '<div class="sidebar-nav-left"><span class="sidebar-nav-icon">' + icon('alert') + '</span><span class="sidebar-label">States & Error Simulator</span></div>' + icon('chevron') +
      '</button>' +
      '</div>' +
      '</div>' +
      '<div class="sidebar-footer">' +
      '<button class="sidebar-nav-btn' + (isSettings ? ' is-active' : '') + '" data-action="go-view" data-view="settings">' +
      '<div class="sidebar-nav-left"><span class="sidebar-nav-icon">' + icon('settings') + '</span>' +
      '<div style="min-width:0"><div class="sidebar-label">Settings</div>' +
      '<div class="sidebar-sub">' + escapeHtml(themeLbl + ' theme · ' + modeLbl) + '</div></div></div>' + icon('chevron') +
      '</button>' +
      '</div>' +
      '</aside></div>';
  }

  function updateHeaderScrollState() {
    var header = document.querySelector('.app-header--root');
    if (!header) return;
    if (window.scrollY > 24) {
      header.classList.add('is-scrolled');
    } else {
      header.classList.remove('is-scrolled');
    }
  }

  window.addEventListener('scroll', updateHeaderScrollState, { passive: true });
  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape' && (state.activeSheet || state.sidebarOpen)) {
      state.activeSheet = null;
      state.sidebarOpen = false;
      saveState();
      render();
    }
  });

  function render() {
    applyTheme();
    var appEl = document.getElementById('app');
    var sidebarEl = document.getElementById('sidebar-root');
    var sheetEl = document.getElementById('sheet-root');

    if (!state.onboarded) {
      appEl.innerHTML = renderOnboarding();
      if (sidebarEl) sidebarEl.innerHTML = '';
      sheetEl.innerHTML = renderSheet();
      bindDynamicInputListeners();
      return;
    }

    var content = '';
    if (state.navStack.length > 0) {
      var top = state.navStack[state.navStack.length - 1];
      if (top.view === 'inspector') content = renderInspectorView(top.params);
      else if (top.view === 'data-sources') content = renderDataSourcesView();
      else if (top.view === 'byok-provider') content = renderByokProviderView(top.params);
      else if (top.view === 'ledger') content = renderLedgerView();
      else if (top.view === 'homescreen-preview') content = renderHomeScreenPreviewView();
      else if (top.view === 'error-states') content = renderErrorStatesView();
    } else {
      if (state.activeView === 'widgets') content = renderWidgetsTab();
      else if (state.activeView === 'gallery') content = renderGalleryTab();
      else if (state.activeView === 'settings') content = renderSettingsTab();
      else content = renderCreateTab();
    }

    appEl.innerHTML = content;
    if (sidebarEl) sidebarEl.innerHTML = renderSidebar();
    sheetEl.innerHTML = renderSheet();
    bindDynamicInputListeners();
    updateHeaderScrollState();
  }

  function bindDynamicInputListeners() {
    var sidebarSearch = document.getElementById('sidebar-search');
    if (sidebarSearch) {
      sidebarSearch.addEventListener('input', function (e) {
        state.sidebarSearch = e.target.value;
        var listEl = document.getElementById('sidebar-widget-list');
        if (listEl) listEl.innerHTML = renderSidebarWidgetsHtml();
      });
    }

    var gallerySearch = document.getElementById('gallery-search');
    if (gallerySearch) {
      gallerySearch.addEventListener('input', function (e) {
        state.gallerySearch = e.target.value;
        saveState();
        var resultsEl = document.getElementById('gallery-results');
        if (resultsEl) resultsEl.innerHTML = renderGalleryGridHtml();
      });
    }

    var studioPrompt = document.getElementById('studio-prompt');
    if (studioPrompt) {
      studioPrompt.addEventListener('input', function (e) {
        state.studio.prompt = e.target.value;
        saveState();
      });
      studioPrompt.addEventListener('keydown', function (e) {
        if (e.key === 'Enter' && !e.shiftKey) {
          e.preventDefault();
          runStudioBuild(studioPrompt.value);
        }
      });
    }

    var askInput = document.getElementById('ask-input');
    if (askInput) {
      askInput.addEventListener('input', function (e) {
        var len = e.target.value.length;
        var countEl = document.getElementById('ask-char-count');
        var sendBtn = document.getElementById('ask-send-btn');
        if (countEl) {
          var w = getWidget(state.activeSheet && state.activeSheet.params && state.activeSheet.params.widgetId);
          countEl.textContent = len + ' / 500 · Context attached: ' + (w ? w.title : 'Widget');
        }
        if (sendBtn) sendBtn.disabled = len === 0;
      });
    }

    var bindField = function (id, getter, setter) {
      var el = document.getElementById(id);
      if (el) {
        el.addEventListener('input', function (e) {
          setter(e.target.value);
          saveState();
        });
      }
    };
    bindField('src-label-input', null, function (v) { state.addSourceForm.label = v; });
    bindField('src-url-input', null, function (v) { state.addSourceForm.url = v; });
    bindField('src-auth-input', null, function (v) { state.addSourceForm.authHeader = v; });
    bindField('src-token-input', null, function (v) { state.addSourceForm.token = v; });

    document.querySelectorAll('[data-action="inspector-title"]').forEach(function (inp) {
      inp.addEventListener('input', function (e) {
        var w = getWidget(e.target.dataset.id);
        if (w) { w.title = e.target.value; saveState(); }
      });
    });
    document.querySelectorAll('[data-action="inspector-data-str"]').forEach(function (inp) {
      inp.addEventListener('input', function (e) {
        var w = getWidget(e.target.dataset.id);
        if (w && w.data) { w.data[e.target.dataset.key] = e.target.value; saveState(); }
      });
    });
    document.querySelectorAll('[data-action="inspector-cl-edit"]').forEach(function (inp) {
      inp.addEventListener('input', function (e) {
        var w = getWidget(e.target.dataset.id);
        var key = e.target.dataset.key;
        var idx = Number(e.target.dataset.idx);
        if (w && w.data && Array.isArray(w.data[key]) && w.data[key][idx]) {
          w.data[key][idx].label = e.target.value;
          if ('text' in w.data[key][idx]) w.data[key][idx].text = e.target.value;
          saveState();
        }
      });
    });
  }

  /* ==================== ACTIONS & AI SIMULATION ==================== */

  function canRunAI(cost) {
    if (state.mode === 'byok') {
      if (!hasConnectedBYOK()) {
        showToast('Connect a BYOK provider key first');
        state.navStack.push({ view: 'byok-provider', params: { providerId: 'anthropic' } });
        saveState();
        render();
        return false;
      }
      return true;
    }
    if (state.credits < cost) {
      if (state.activeView === 'studio' && state.navStack.length === 0) {
        getStudioMessages().push({
          role: 'assistant',
          kind: 'nocredits',
          text: 'You have 0 hosted credits remaining. Buy a consumable pack or connect your own free API key to build and edit widgets.'
        });
        saveState();
        render();
        scrollCreateToBottom();
      } else {
        showToast('Not enough credits — top up or switch to Free BYOK');
        state.activeSheet = { type: 'paywall' };
        saveState();
        render();
      }
      return false;
    }
    return true;
  }

  function scrollCreateToBottom() {
    setTimeout(function () {
      window.scrollTo({ top: document.body.scrollHeight, behavior: 'smooth' });
    }, 30);
  }

  function chargeAI(cost, title) {
    state.dailyCallsUsed = Math.min(999, state.dailyCallsUsed + 1);
    if (state.mode === 'credits') {
      state.credits = Math.max(0, state.credits - cost);
      state.ledger.unshift({
        id: 'l-' + Date.now(),
        type: cost >= 5 ? 'build' : 'ask',
        title: title,
        meta: 'Just now · Hosted API',
        delta: -cost
      });
    } else {
      var prov = getActiveProvider();
      state.ledger.unshift({
        id: 'l-' + Date.now(),
        type: 'byok',
        title: title + ' (BYOK)',
        meta: 'Just now · ' + prov.builderModel + ' · $0 fee',
        delta: 0
      });
    }
  }

  function applyStudioModification(promptText) {
    var lower = promptText.toLowerCase();
    var needsSource = null;

    if (lower.indexOf('reminder') !== -1) {
      var cal = state.nativeSources.find(function (s) { return s.id === 'ns-cal'; });
      if (cal && !cal.enabled) needsSource = 'Apple Calendar & Reminders';
    }
    if (lower.indexOf('mcp') !== -1) {
      needsSource = 'Remote MCP (mcp.myserver.dev/mcp)';
    }

    var targetWidget = state.studio.draftWidgetId
      ? state.widgets.find(function (w) { return w.id === state.studio.draftWidgetId; })
      : null;

    var assistantSummary = '';
    if (!targetWidget) {
      var newId = 'w-custom-' + Date.now();
      var kind = 'custom';
      var dataObj = {
        kicker: lower.indexOf('mcp') !== -1 ? 'Remote MCP · 4 tools' : 'Studio Custom Build',
        headline: promptText.length > 38 ? promptText.slice(0, 38) + '…' : promptText,
        bullets: ['Synced with WidgetKit timeline', 'Dual-model routing ready', 'Tap Ask for live Q&A']
      };
      var theme = lower.indexOf('berry') !== -1 ? 'berry' : (lower.indexOf('lime') !== -1 ? 'lime' : 'cobalt');
      var title = promptText.slice(0, 26);

      if (lower.indexOf('water') !== -1 || lower.indexOf('hydration') !== -1) {
        kind = 'water';
        theme = 'adaptive';
        title = 'Hydration Tracker';
        dataObj = { cups: 2, goal: 8 };
      } else if (lower.indexOf('launch') !== -1 || lower.indexOf('countdown') !== -1) {
        kind = 'launch';
        theme = 'berry';
        title = 'Launch Countdown';
        dataObj = {
          dateLabel: 'Thu, Jan 14',
          headline: 'Launch in 31 days',
          tasks: [
            { label: 'QA', done: true },
            { label: 'Pricing page', done: false },
            { label: 'Press kit', done: false }
          ]
        };
      } else if (lower.indexOf('meeting') !== -1 || lower.indexOf('calendar') !== -1) {
        kind = 'meeting';
        theme = 'cobalt';
        title = 'Morning Meeting Brief';
        dataObj = {
          inMinutes: 'In 24m',
          meetingTitle: 'Budget review',
          bullets: ['Bring Q1 numbers', 'Decide team offsite', 'Cedar + video']
        };
      }

      var created = {
        id: newId,
        kind: kind,
        title: title,
        theme: theme,
        refreshMode: kind === 'water' || kind === 'launch' ? 'local' : 'ai',
        sources: lower.indexOf('mcp') !== -1 ? ['Remote MCP'] : (kind === 'meeting' ? ['Apple Calendar (EventKit)'] : ['Local Storage']),
        externalDomain: lower.indexOf('mcp') !== -1 ? 'mcp.myserver.dev' : (kind === 'meeting' ? 'meet.google.com' : 'None (On-device)'),
        onHomeScreen: true,
        fontScale: lower.indexOf('larger') !== -1 ? 'large' : 'normal',
        showProgress: true,
        confirmWrites: true,
        locationEnabled: false,
        pauseInactive7d: true,
        cadence: 'Auto (iOS)',
        data: dataObj
      };
      state.widgets.unshift(created);
      state.studio.draftWidgetId = newId;
      state.widgetChats = state.widgetChats || {};
      state.widgetChats[newId] = (state.studio.messages || []).slice();
      state.studio.messages = [];
      chargeAI(5, 'Built "' + created.title + '"');
      assistantSummary = 'Built "' + created.title + '" with interactive WidgetKit support. Try switching S/M/L or Light/Dark/Tinted, or ask me to adjust it below.';
    } else {
      if (lower.indexOf('larger') !== -1 || lower.indexOf('bigger') !== -1) targetWidget.fontScale = 'large';
      if (lower.indexOf('progress') !== -1) targetWidget.showProgress = true;
      if (lower.indexOf('berry') !== -1) targetWidget.theme = 'berry';
      if (lower.indexOf('cobalt') !== -1 || lower.indexOf('blue') !== -1) targetWidget.theme = 'cobalt';
      if (lower.indexOf('lime') !== -1) targetWidget.theme = 'lime';
      if (lower.indexOf('mcp') !== -1) {
        if (targetWidget.sources.indexOf('Remote MCP') === -1) targetWidget.sources.push('Remote MCP');
        targetWidget.externalDomain = 'mcp.myserver.dev';
      }
      if (lower.indexOf('reminder') !== -1 && targetWidget.sources.indexOf('Reminders') === -1) {
        targetWidget.sources.push('Reminders');
      }
      chargeAI(5, 'Edited "' + targetWidget.title + '"');
      assistantSummary = 'Updated "' + targetWidget.title + '". You can keep refining it here or tap Add at the top.';
    }

    if (lower.indexOf('5m') !== -1 || lower.indexOf('5 min') !== -1 || lower.indexOf('interval') !== -1 || lower.indexOf('timeline') !== -1) {
      state.studio.pendingEscalation = { widgetId: state.studio.draftWidgetId };
    }

    getStudioMessages().push({
      role: 'assistant',
      text: assistantSummary,
      widgetId: state.studio.draftWidgetId
    });

    if (needsSource) {
      state.activeSheet = { type: 'widget-access', params: { sourceName: needsSource } };
    } else {
      showToast('WidgetKit spec ready!');
    }
  }

  function runStudioBuild(promptText) {
    var text = (promptText || '').trim();
    if (!text) {
      showToast('Describe what you want to build or change');
      return;
    }
    if (!state.aiConsentAccepted) {
      state.pendingPromptAction = { kind: 'studio', prompt: text };
      state.activeSheet = { type: 'privacy-consent' };
      saveState();
      render();
      return;
    }
    if (!canRunAI(5)) return;

    if (genTimer) clearInterval(genTimer);
    getStudioMessages().push({ role: 'user', text: text });
    state.studio.prompt = '';
    state.studio.generating = true;
    state.studio.genStep = 0;
    render();
    scrollCreateToBottom();

    genTimer = setInterval(function () {
      state.studio.genStep += 1;
      if (state.studio.genStep >= 3) {
        clearInterval(genTimer);
        genTimer = null;
        state.studio.generating = false;
        applyStudioModification(text);
        saveState();
        render();
        scrollCreateToBottom();
        return;
      }
      render();
    }, 300);
  }

  function handleAction(action, el) {
    switch (action) {

      case 'ob-next':
        state.onboarding.step = Math.min(2, (state.onboarding.step || 0) + 1);
        window.scrollTo(0, 0);
        break;

      case 'ob-prev':
        state.onboarding.step = Math.max(0, (state.onboarding.step || 0) - 1);
        window.scrollTo(0, 0);
        break;

      case 'ob-hero':
        state.onboarding.heroIdx = Number(el.dataset.idx) || 0;
        break;

      case 'ob-demo-water':
        state.onboarding.demoCups = state.onboarding.demoCups >= 8 ? 5 : (state.onboarding.demoCups || 6) + 1;
        state.onboarding.triedInteractive = true;
        break;

      case 'ob-demo-task':
        state.onboarding.demoTaskDone = !state.onboarding.demoTaskDone;
        state.onboarding.triedInteractive = true;
        break;

      case 'ob-pick-vibe':
        state.onboarding.vibe = el.dataset.vibe;
        break;

      case 'ob-finish-vibe': {
        var vibeKey = (state.onboarding && state.onboarding.vibe) || 'meetings';
        var vibeObj = OB_VIBES[vibeKey] || OB_VIBES.meetings;
        state.mode = 'credits';
        state.credits = Math.max(state.credits || 0, 50);
        state.onboarded = true;
        state.activeView = 'studio';
        state.studio.messages = [];
        state.studio.draftWidgetId = null;
        state.studio.pendingEscalation = null;
        state.studio.prompt = vibeObj.prompt;
        window.scrollTo(0, 0);
        break;
      }

      case 'onboarding-skip':
        state.mode = 'credits';
        state.credits = Math.max(state.credits || 0, 50);
        state.onboarded = true;
        state.activeView = 'studio';
        state.studio.messages = [];
        state.studio.draftWidgetId = null;
        state.studio.pendingEscalation = null;
        state.studio.prompt = '';
        window.scrollTo(0, 0);
        break;

      case 'open-sidebar':
        state.sidebarOpen = true;
        state.sidebarSearch = '';
        break;

      case 'close-sidebar':
      case 'sidebar-backdrop':
        state.sidebarOpen = false;
        break;

      case 'go-view':
        state.navStack = [];
        state.activeView = el.dataset.view;
        state.sidebarOpen = false;
        window.scrollTo(0, 0);
        break;

      case 'sidebar-push':
        state.sidebarOpen = false;
        state.navStack.push({ view: el.dataset.view, params: {} });
        window.scrollTo(0, 0);
        break;

      case 'open-widget-in-studio': {
        var targetWObj = getWidget(el.dataset.id);
        if (targetWObj) {
          ensureWidgetChat(targetWObj);
          state.studio.draftWidgetId = targetWObj.id;
          state.studio.pendingEscalation = null;
          state.navStack = [];
          state.activeView = 'studio';
          state.sidebarOpen = false;
          window.scrollTo(0, 0);
        }
        break;
      }

      case 'open-widget-settings':
        state.activeSheet = { type: 'widget-settings', params: { widgetId: el.dataset.id } };
        break;

      case 'widget-settings-sources':
        state.activeSheet = null;
        state.navStack.push({ view: 'data-sources', params: {} });
        window.scrollTo(0, 0);
        break;

      case 'go-gallery-local':
        state.navStack = [];
        state.activeView = 'gallery';
        state.galleryFilter = 'Free · Local';
        state.sidebarOpen = false;
        window.scrollTo(0, 0);
        break;

      case 'nav-back':
        state.navStack.pop();
        window.scrollTo(0, 0);
        break;

      case 'push-view':
        state.navStack.push({ view: el.dataset.view, params: {} });
        window.scrollTo(0, 0);
        break;

      case 'inspect-widget':
        state.navStack.push({ view: 'inspector', params: { widgetId: el.dataset.id } });
        window.scrollTo(0, 0);
        break;

      case 'join-meeting':
        showToast('Joining Cedar + video room...');
        return;

      case 'toggle-launch-task': {
        var lw = getWidget(el.dataset.id);
        var idx = Number(el.dataset.index);
        if (lw && lw.data.tasks && lw.data.tasks[idx]) {
          lw.data.tasks[idx].done = !lw.data.tasks[idx].done;
        }
        break;
      }

      case 'pickleball-point': {
        var pw = getWidget(el.dataset.id);
        var side = el.dataset.side;
        if (pw && (side === 'wins' || side === 'losses')) {
          pw.data.history = pw.data.history || [];
          pw.data.history.push(side);
          pw.data[side] = (pw.data[side] || 0) + 1;
        }
        break;
      }

      case 'pickleball-undo': {
        var uw = getWidget(el.dataset.id);
        if (uw && uw.data.history && uw.data.history.length) {
          var last = uw.data.history.pop();
          uw.data[last] = Math.max(0, (uw.data[last] || 0) - 1);
        }
        break;
      }

      case 'water-plus': {
        var ww = getWidget(el.dataset.id);
        if (ww) {
          ww.data.cups = ww.data.cups >= (ww.data.goal + 4) ? 0 : (ww.data.cups || 0) + 1;
          showToast(ww.data.cups >= ww.data.goal ? 'Hydration goal reached!' : 'Logged +1 cup (' + ww.data.cups + '/' + ww.data.goal + ')');
        }
        break;
      }

      case 'gallery-water-plus':
        state.galleryWaterDemo = state.galleryWaterDemo >= 10 ? 0 : state.galleryWaterDemo + 1;
        break;

      case 'gallery-pickle-win':
        state.galleryPickleWins += 1;
        break;

      case 'set-widgets-filter':
        state.widgetsFilter = el.dataset.filter;
        break;

      case 'new-blank-studio':
      case 'create-reset-chat':
        state.navStack = [];
        state.activeView = 'studio';
        state.sidebarOpen = false;
        state.studio.messages = [];
        state.studio.draftWidgetId = null;
        state.studio.prompt = '';
        state.studio.pendingEscalation = null;
        window.scrollTo(0, 0);
        break;

      case 'studio-escalation-keep':
        state.studio.pendingEscalation = null;
        showToast('Kept manual refresh cadence');
        break;

      case 'studio-escalation-approve': {
        var ew = state.studio.draftWidgetId ? getWidget(state.studio.draftWidgetId) : null;
        if (ew) {
          ew.cadence = 'Auto (iOS)';
          if (ew.sources.indexOf('Remote MCP') === -1) ew.sources.push('Remote MCP');
        }
        state.studio.pendingEscalation = null;
        showToast('Approved Auto (iOS) refresh & Remote MCP');
        break;
      }

      case 'studio-size':
        state.studio.size = el.dataset.size;
        break;

      case 'studio-surface':
        state.studio.surface = el.dataset.surface;
        break;

      case 'studio-chip': {
        state.studio.prompt = el.dataset.prompt;
        var sp = document.getElementById('studio-prompt');
        if (sp) sp.value = state.studio.prompt;
        runStudioBuild(state.studio.prompt);
        return;
      }

      case 'studio-submit': {
        var box = document.getElementById('studio-prompt');
        runStudioBuild(box ? box.value : state.studio.prompt);
        return;
      }

      case 'set-gallery-filter':
        state.galleryFilter = el.dataset.filter;
        break;

      case 'clear-gallery-search':
        state.gallerySearch = '';
        break;

      case 'use-template': {
        var tpl = GALLERY_TEMPLATES.find(function (t) { return t.id === el.dataset.tpl; });
        if (tpl) {
          var copy = JSON.parse(JSON.stringify(tpl.widgetSpec));
          copy.id = 'w-' + Date.now();
          copy.onHomeScreen = true;
          state.widgets.unshift(copy);
          state.navStack = [];
          state.activeView = 'widgets';
          showToast('Added "' + tpl.title + '" to My Widgets');
        }
        break;
      }

      case 'customize-template': {
        var ctpl = GALLERY_TEMPLATES.find(function (t) { return t.id === el.dataset.tpl; });
        if (ctpl) {
          var custom = JSON.parse(JSON.stringify(ctpl.widgetSpec));
          custom.id = 'w-' + Date.now();
          state.widgets.unshift(custom);
          state.studio.draftWidgetId = custom.id;
          state.studio.pendingEscalation = null;
          state.widgetChats = state.widgetChats || {};
          state.widgetChats[custom.id] = [
            { role: 'user', text: 'Customize ' + ctpl.title },
            { role: 'assistant', text: 'Loaded "' + ctpl.title + '". Tell me what you\'d like to change below.', widgetId: custom.id }
          ];
          state.navStack = [];
          state.activeView = 'studio';
          window.scrollTo(0, 0);
        }
        break;
      }

      case 'set-appearance':
        state.appearance = el.dataset.appearance;
        applyTheme();
        break;

      case 'set-ai-mode':
        state.mode = el.dataset.mode;
        break;

      case 'set-ai-mode-and-toast':
        state.mode = el.dataset.mode;
        showToast('Switched to Free BYOK mode');
        break;

      case 'step-cap':
        state.dailyCallCap = Math.max(5, Math.min(100, state.dailyCallCap + Number(el.dataset.delta)));
        break;

      case 'open-provider':
        state.showKeyPlain = false;
        state.navStack.push({ view: 'byok-provider', params: { providerId: el.dataset.provider } });
        break;

      case 'toggle-key-vis': {
        var ki = document.getElementById('byok-key-input');
        var provVis = state.providers.find(function (p) { return p.id === (state.navStack[state.navStack.length - 1].params.providerId); });
        if (ki && provVis) provVis.apiKey = ki.value;
        state.showKeyPlain = !state.showKeyPlain;
        break;
      }

      case 'fill-demo-key': {
        var fp = state.providers.find(function (p) { return p.id === el.dataset.provider; });
        if (fp) {
          fp.keyError = '';
          fp.apiKey = fp.id === 'anthropic' ? 'sk-ant-••••9a4f' :
            (fp.id === 'gemini' ? 'AIza••••7k2Q' :
              (fp.id === 'openai' ? 'sk-proj-••••7721' : 'ollama-local-token'));
        }
        break;
      }

      case 'test-provider-key': {
        var tp = state.providers.find(function (p) { return p.id === el.dataset.provider; });
        var tInput = document.getElementById('byok-key-input');
        if (tp && tInput) tp.apiKey = tInput.value.trim();
        if (tp && (!tp.apiKey || tp.apiKey.length < 6) && tp.id !== 'custom') {
          tp.lastTested = '';
          tp.keyError = 'Invalid Key (401) state handled inline. Re-enter valid credentials above.';
          showToast('401 Invalid Key');
        } else if (tp) {
          tp.keyError = '';
          tp.lastTested = 'Connected · 240ms latency';
          showToast('Connected · 240ms latency');
        }
        break;
      }

      case 'sim-invalid-key': {
        var sip = state.providers.find(function (p) { return p.id === el.dataset.provider; });
        if (sip) {
          sip.lastTested = '';
          sip.keyError = 'Invalid Key (401) state handled inline if verification fails. Re-enter valid credentials above.';
        }
        break;
      }

      case 'pick-builder-model': {
        var bp = state.providers.find(function (p) { return p.id === el.dataset.provider; });
        if (bp) bp.builderModel = el.dataset.model;
        break;
      }

      case 'pick-refresh-model': {
        var rp = state.providers.find(function (p) { return p.id === el.dataset.provider; });
        if (rp) rp.refreshModel = el.dataset.model;
        break;
      }

      case 'save-provider-key': {
        var spItem = state.providers.find(function (p) { return p.id === el.dataset.provider; });
        var keyEl = document.getElementById('byok-key-input');
        var epEl = document.getElementById('byok-endpoint-input');
        if (spItem) {
          if (keyEl) spItem.apiKey = keyEl.value.trim();
          if (epEl) spItem.endpoint = epEl.value.trim();
          if (!spItem.apiKey && spItem.id !== 'custom') {
            spItem.keyError = 'Enter a valid API key or tap Paste Demo Key.';
            break;
          }
          spItem.keyError = '';
          spItem.connected = true;
          state.mode = 'byok';
          showToast(spItem.name + ' saved to iOS Keychain');
          state.navStack.pop();
        }
        break;
      }

      case 'remove-provider-key': {
        var remP = state.providers.find(function (p) { return p.id === el.dataset.provider; });
        if (remP) {
          remP.apiKey = '';
          remP.connected = false;
          remP.lastTested = '';
          remP.keyError = '';
          showToast('Removed key from Keychain');
        }
        break;
      }

      case 'inspector-preview-size': {
        state.inspectorPreviewSize = el.dataset.size;
        break;
      }

      case 'inspector-theme': {
        var thw = getWidget(el.dataset.id);
        if (thw) thw.theme = el.dataset.theme;
        break;
      }

      case 'inspector-font-design': {
        var fdw = getWidget(el.dataset.id);
        if (fdw) fdw.fontDesign = el.dataset.font;
        break;
      }

      case 'inspector-data-num': {
        var dnw = getWidget(el.dataset.id);
        if (dnw && dnw.data) {
          var key = el.dataset.key;
          var delta = Number(el.dataset.delta || 0);
          dnw.data[key] = Math.max(0, Number(dnw.data[key] || 0) + delta);
        }
        break;
      }

      case 'inspector-cl-toggle': {
        var ctw = getWidget(el.dataset.id);
        if (ctw && ctw.data && Array.isArray(ctw.data[el.dataset.key])) {
          var ti = Number(el.dataset.idx);
          if (ctw.data[el.dataset.key][ti]) ctw.data[el.dataset.key][ti].done = !ctw.data[el.dataset.key][ti].done;
        }
        break;
      }

      case 'inspector-cl-del': {
        var cdw = getWidget(el.dataset.id);
        if (cdw && cdw.data && Array.isArray(cdw.data[el.dataset.key])) {
          cdw.data[el.dataset.key].splice(Number(el.dataset.idx), 1);
        }
        break;
      }

      case 'inspector-cl-add': {
        var caw = getWidget(el.dataset.id);
        var addInp = document.getElementById('inspector-cl-add-' + el.dataset.key);
        var val = addInp ? addInp.value.trim() : '';
        if (caw && val) {
          caw.data = caw.data || {};
          caw.data[el.dataset.key] = caw.data[el.dataset.key] || [];
          caw.data[el.dataset.key].push({ label: val, done: false });
        }
        break;
      }

      case 'inspector-refresh-mode': {
        var iw = getWidget(el.dataset.id);
        if (iw) iw.refreshMode = el.dataset.mode;
        break;
      }

      case 'inspector-cadence': {
        var cw = getWidget(el.dataset.id);
        if (cw) cw.cadence = el.dataset.cadence;
        break;
      }

      case 'inspector-toggle': {
        var tw = getWidget(el.dataset.id);
        if (tw) tw[el.dataset.field] = !tw[el.dataset.field];
        break;
      }

      case 'inspector-toggle-font': {
        var fw = getWidget(el.dataset.id);
        if (fw) fw.fontScale = fw.fontScale === 'large' ? 'normal' : 'large';
        break;
      }

      case 'inspector-fix-ai': {
        var ip = document.getElementById('inspector-prompt');
        var msg = ip ? ip.value.trim() : '';
        if (!msg) {
          showToast('Describe the change first');
          return;
        }
        if (!canRunAI(5)) return;
        var fixW = getWidget(el.dataset.id);
        if (fixW) ensureWidgetChat(fixW);
        state.studio.draftWidgetId = el.dataset.id;
        getStudioMessages().push({ role: 'user', text: msg });
        applyStudioModification(msg);
        state.navStack = [];
        state.activeView = 'studio';
        window.scrollTo(0, 0);
        break;
      }

      case 'delete-widget': {
        var delId = el.dataset.id;
        state.widgets = state.widgets.filter(function (w) { return w.id !== delId; });
        if (state.widgetChats) delete state.widgetChats[delId];
        if (state.studio.draftWidgetId === delId) {
          state.studio.draftWidgetId = null;
          state.studio.messages = [];
        }
        state.activeSheet = null;
        if (state.navStack.length > 0 && state.navStack[state.navStack.length - 1].view === 'inspector') {
          state.navStack.pop();
        }
        window.scrollTo(0, 0);
        showToast('Widget deleted');
        break;
      }

      case 'toggle-native-source': {
        var ns = state.nativeSources.find(function (s) { return s.id === el.dataset.id; });
        if (ns) ns.enabled = !ns.enabled;
        break;
      }

      case 'toggle-token-source': {
        var ts = state.tokenSources.find(function (s) { return s.id === el.dataset.id; });
        if (ts) ts.enabled = !ts.enabled;
        break;
      }

      case 'toggle-remote-endpoint': {
        var rep = state.remoteEndpoints.find(function (s) { return s.id === el.dataset.id; });
        if (rep) rep.enabled = !rep.enabled;
        break;
      }

      case 'toggle-mcp-expand': {
        var mep = state.remoteEndpoints.find(function (s) { return s.id === el.dataset.id; });
        if (mep) mep.expanded = !mep.expanded;
        break;
      }

      case 'toggle-mcp-readonly': {
        var rme = state.remoteEndpoints.find(function (s) { return s.id === el.dataset.id; });
        if (rme) rme.readOnly = !rme.readOnly;
        break;
      }

      case 'test-saved-mcp': {
        var tme = state.remoteEndpoints.find(function (s) { return s.id === el.dataset.id; });
        if (tme) {
          tme.testStatus = '200 OK · Re-verified · ' + (tme.tools ? tme.tools.length : 0) + ' tools healthy (142ms)';
          showToast('Remote MCP healthy (142ms)');
        }
        break;
      }

      case 'remove-endpoint':
        state.remoteEndpoints = state.remoteEndpoints.filter(function (s) { return s.id !== el.dataset.id; });
        showToast('Endpoint removed');
        break;

      case 'open-add-source': {
        var kind = el.dataset.kind || 'API Token';
        state.addSourceForm = kind === 'Remote MCP'
          ? {
              kind: 'Remote MCP',
              label: 'Workspace MCP Server',
              url: 'https://mcp.myserver.dev/mcp',
              authHeader: 'Authorization: Bearer',
              token: 'mcp_••••••••7d2k',
              readOnly: true,
              testResult: ''
            }
          : {
              kind: kind,
              label: 'Team GitHub Issues',
              url: 'https://api.github.com/repos/...',
              authHeader: 'Authorization: Bearer',
              token: 'ghp_••••••••8x3m',
              readOnly: true,
              testResult: '200 OK · JSON parsed (14 items · 180ms)'
            };
        state.activeSheet = { type: 'add-source' };
        break;
      }

      case 'add-src-tab': {
        var newKind = el.dataset.kind;
        state.addSourceForm.kind = newKind;
        if (newKind === 'Remote MCP') {
          state.addSourceForm.label = 'Custom Remote MCP';
          state.addSourceForm.url = 'https://mcp.example.dev/mcp';
          state.addSourceForm.token = 'mcp_••••••••4k9p';
          state.addSourceForm.testResult = '';
        } else if (newKind === 'REST / RSS') {
          state.addSourceForm.label = 'Engineering RSS / JSON';
          state.addSourceForm.url = 'https://status.example.dev/api/v2/summary.json';
          state.addSourceForm.token = 'Optional';
          state.addSourceForm.testResult = '';
        } else {
          state.addSourceForm.label = 'Team GitHub Issues';
          state.addSourceForm.url = 'https://api.github.com/repos/...';
          state.addSourceForm.token = 'ghp_••••••••8x3m';
          state.addSourceForm.testResult = '';
        }
        break;
      }

      case 'toggle-add-src-readonly':
        state.addSourceForm.readOnly = !state.addSourceForm.readOnly;
        break;

      case 'test-endpoint-sheet':
        state.addSourceForm.testResult = state.addSourceForm.kind === 'Remote MCP'
          ? '200 OK · Streamable HTTP connected · 4 read-only tools discovered (165ms)'
          : '200 OK · JSON parsed (14 items · 180ms)';
        showToast('200 OK · Endpoint reachable');
        break;

      case 'submit-add-source': {
        var form = state.addSourceForm;
        var lbl = (form.label || '').trim();
        var urlVal = (form.url || '').trim();
        if (!lbl || !urlVal) {
          showToast('Enter a Label and Endpoint URL');
          return;
        }
        if (form.kind === 'API Token') {
          state.tokenSources.push({
            id: 'ts-' + Date.now(),
            name: lbl,
            detail: (form.token || 'tok_••••1a2b') + ' · ' + (form.readOnly ? 'Read-only' : 'Read-write'),
            endpoint: urlVal,
            authHeader: form.authHeader,
            readOnly: form.readOnly,
            enabled: true
          });
        } else {
          state.remoteEndpoints.push({
            id: 'ep-' + Date.now(),
            kind: form.kind,
            name: lbl,
            url: urlVal,
            authHeader: form.authHeader,
            tokenMask: form.token || 'Bearer Token',
            readOnly: form.readOnly,
            enabled: true,
            tools: form.kind === 'Remote MCP' ? ['list_items', 'get_status', 'search_docs', 'read_feed'] : [],
            expanded: true,
            testStatus: form.testResult || '200 OK · Verified'
          });
        }
        state.activeSheet = null;
        showToast('Saved "' + lbl + '" to Keychain');
        break;
      }

      case 'set-ledger-filter':
        state.ledgerFilter = el.dataset.filter;
        break;

      case 'set-home-surface':
        state.homePreview.surface = el.dataset.surface;
        break;

      case 'toggle-widget-picker':
        state.homePreview.pickerOpen = !state.homePreview.pickerOpen;
        break;

      case 'pick-homescreen-widget':
        state.homePreview.selectedWidgetId = el.dataset.id;
        state.homePreview.pickerOpen = false;
        break;

      case 'open-paywall':
        state.activeSheet = { type: 'paywall' };
        break;

      case 'select-pack':
        state.selectedPackId = el.dataset.pack;
        break;

      case 'confirm-purchase': {
        var pack = PACKS.find(function (p) { return p.id === state.selectedPackId; }) || PACKS[1];
        state.mode = 'credits';
        state.credits += pack.credits;
        state.ledger.unshift({
          id: 'l-' + Date.now(),
          type: 'grant',
          title: 'Purchased ' + pack.credits.toLocaleString() + ' Credits',
          meta: 'Apple ID IAP · ' + pack.price,
          delta: pack.credits
        });
        state.activeSheet = null;
        showToast('+' + pack.credits.toLocaleString() + ' credits added!');
        break;
      }

      case 'paywall-switch-byok':
        state.mode = 'byok';
        state.activeSheet = null;
        state.activeView = 'settings';
        state.navStack = [{ view: 'byok-provider', params: { providerId: 'anthropic' } }];
        break;

      case 'open-ask-ai':
        state.activeSheet = { type: 'ask-ai', params: { widgetId: el.dataset.id } };
        break;

      case 'ask-chip': {
        var aiInput = document.getElementById('ask-input');
        if (aiInput) {
          aiInput.value = el.dataset.text;
          aiInput.dispatchEvent(new Event('input'));
        }
        return;
      }

      case 'ask-refresh-now': {
        var rw = getWidget(el.dataset.id);
        if (!canRunAI(1)) return;
        chargeAI(1, 'Ask AI · Refresh ' + (rw ? rw.title : 'Widget'));
        showToast('Refreshed widget snapshot');
        break;
      }

      case 'submit-ask': {
        var askBox = document.getElementById('ask-input');
        var q = askBox ? askBox.value.trim() : '';
        if (!q) return;
        if (!state.aiConsentAccepted) {
          state.pendingPromptAction = { kind: 'ask', widgetId: el.dataset.id, question: q };
          state.activeSheet = { type: 'privacy-consent' };
          break;
        }
        if (!canRunAI(1)) return;
        var wid = el.dataset.id;
        var targetW = getWidget(wid);
        state.askHistory[wid] = state.askHistory[wid] || [];
        state.askHistory[wid].push({ role: 'user', text: q });
        var reply = targetW && targetW.kind === 'meeting'
          ? 'AI Recommendation:\n1. Open Q1 SaaS gross margin sheet\n2. Review hiring headcount delta\n3. Confirm Cedar + video offsite venue quotes'
          : (targetW && targetW.kind === 'launch'
            ? 'Launch is 31 days out. Pricing page and Press kit remain unchecked.'
            : 'Using current on-device snapshot + attached sources: all metrics are current.');
        state.askHistory[wid].push({ role: 'ai', text: reply });
        chargeAI(1, 'Ask AI · ' + (targetW ? targetW.title : 'Widget'));
        break;
      }

      case 'open-add-home':
        state.activeSheet = { type: 'add-to-home', params: { widgetId: el.dataset.id } };
        break;

      case 'ath-size':
        state.addToHome.size = el.dataset.size;
        break;

      case 'ath-surface':
        state.addToHome.surface = el.dataset.surface;
        break;

      case 'copy-widget-name': {
        var name = el.dataset.name || 'Widget';
        var matchW = state.widgets.find(function (w) { return w.title === name; });
        if (matchW) matchW.onHomeScreen = true;
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(name).catch(function () {});
        }
        state.activeSheet = null;
        if (matchW) {
          ensureWidgetChat(matchW);
          state.studio.draftWidgetId = matchW.id;
          state.navStack = [];
          state.activeView = 'studio';
        }
        showToast('Copied "' + name + '" — add via iOS Home Screen');
        break;
      }

      case 'open-privacy-consent':
        state.activeSheet = { type: 'privacy-consent' };
        break;

      case 'accept-privacy-consent': {
        state.aiConsentAccepted = true;
        var pending = state.pendingPromptAction;
        state.pendingPromptAction = null;
        state.activeSheet = null;
        saveState();
        render();
        if (pending && pending.kind === 'studio') {
          runStudioBuild(pending.prompt);
        } else if (pending && pending.kind === 'ask') {
          state.activeSheet = { type: 'ask-ai', params: { widgetId: pending.widgetId } };
          render();
          var boxAfter = document.getElementById('ask-input');
          if (boxAfter) {
            boxAfter.value = pending.question;
            boxAfter.dispatchEvent(new Event('input'));
          }
        } else {
          showToast('AI privacy disclosure accepted');
        }
        return;
      }

      case 'grant-widget-access': {
        var srcName = el.dataset.source;
        state.nativeSources.forEach(function (s) {
          if (s.name === srcName || srcName.indexOf(s.name.split(' ')[1]) !== -1) s.enabled = true;
        });
        if (srcName.indexOf('MCP') !== -1 && state.remoteEndpoints[0]) {
          state.remoteEndpoints[0].enabled = true;
        }
        state.activeSheet = null;
        showToast(srcName + ' activated (Read-Only)');
        break;
      }

      case 'sim-retry-429':
        showToast('Retrying GitHub API after backoff... 200 OK!');
        return;

      case 'sim-resume-7d':
        showToast('Background WidgetKit timeline resumed');
        return;

      case 'sim-zero-credits':
        state.mode = 'credits';
        state.credits = 0;
        state.dailyCallsUsed = state.dailyCallCap;
        state.activeSheet = { type: 'paywall' };
        break;

      case 'clear-cache':
        showToast('Cleared stale WidgetKit timeline cache');
        return;

      case 'export-backup': {
        var payload = {
          exportedAt: new Date().toISOString(),
          mode: state.mode,
          appearance: state.appearance,
          widgets: state.widgets,
          remoteEndpoints: state.remoteEndpoints.map(function (e) {
            return { kind: e.kind, name: e.name, url: e.url, readOnly: e.readOnly, tools: e.tools };
          }),
          note: 'BYOK API keys and Remote MCP bearer tokens remain encrypted in iOS Keychain and are excluded.'
        };
        var blob = new Blob([JSON.stringify(payload, null, 2)], { type: 'application/json' });
        var url = URL.createObjectURL(blob);
        var a = document.createElement('a');
        a.href = url;
        a.download = 'aiwidgetmaker-backup.json';
        document.body.appendChild(a);
        a.click();
        document.body.removeChild(a);
        setTimeout(function () { URL.revokeObjectURL(url); }, 1000);
        showToast('Exported aiwidgetmaker-backup.json');
        return;
      }

      case 'replay-onboarding':
        state.onboarding.step = 0;
        state.onboarding.triedInteractive = false;
        state.onboarded = false;
        state.navStack = [];
        window.scrollTo(0, 0);
        break;

      case 'reset-demo':
        localStorage.removeItem(STORAGE_KEY);
        state = createDefaultState();
        showToast('Demo data reset to defaults');
        break;

      case 'close-sheet':
      case 'backdrop-close':
        state.activeSheet = null;
        break;

      default:
        return;
    }

    saveState();
    render();
  }

  document.addEventListener('click', function (e) {
    var actionEl = e.target.closest('[data-action]');
    if (!actionEl) return;
    var action = actionEl.dataset.action;

    if (action === 'backdrop-close' && e.target !== actionEl) {
      return;
    }

    if (action === 'sidebar-backdrop' && e.target !== actionEl) {
      return;
    }

    if (action === 'join-meeting' || action === 'toggle-launch-task' || action === 'pickleball-point' || action === 'pickleball-undo' || action === 'water-plus' || action === 'gallery-water-plus' || action === 'gallery-pickle-win') {
      e.stopPropagation();
    }

    handleAction(action, actionEl);
  });

  render();
})();
