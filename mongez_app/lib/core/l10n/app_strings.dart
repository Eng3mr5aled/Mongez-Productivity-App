/// Bilingual localization dictionary supporting:
/// - Egyptian Arabic (العامية المصرية · RTL) — code 'ar'
/// - English (LTR) — code 'en'
class AppStrings {
  AppStrings(this.langCode);

  final String langCode;
  bool get isArabic => langCode == 'ar';

  String get appName => isArabic ? 'مُنجِز' : 'Mongez';
  String get appTagline => isArabic
      ? 'إنجاز حقيقي.. وسيب الموبايل علينا'
      : 'Real output. Leave the phone to us.';

  // Navigation
  String get navFocus => isArabic ? 'التركيز والبومودورو' : 'Focus & Timer';
  String get navTasks => isArabic ? 'مهام اليوم' : 'Daily Tasks';
  String get navNotes => isArabic ? 'نوتس التابلت والسبورة' : 'Tab Notes & Canvas';
  String get navShield => isArabic ? 'التحكم في الموبايل' : 'Phone Shield';
  String get navStats => isArabic ? 'إحصائيات الإنجاز' : 'Eng. Metrics';
  String get navDevices => isArabic ? 'الأجهزة والربط' : 'Devices & Sync';
  String get navSettings => isArabic ? 'الإعدادات والتحكم' : 'Settings';

  // Status & Focus
  String get focusActive => isArabic
      ? 'وضع الإنجاز شغال 🔒 الموبايل تحت الحماية'
      : 'Deep Focus Active 🔒 Phone Vaulted';
  String get focusBreak => isArabic
      ? 'عاش يا هندسة! خدلك بريك وريّح عينك'
      : 'Solid block, Engineer! Take a recharge break';
  String get focusIdle => isArabic
      ? 'جاهز نبدأ جلسة شغل؟ اختار تاسك ودوس يلا'
      : 'Ready to lock in? Pick a task and start';

  String get startFocus => isArabic ? 'يلا نركز' : 'Start Focus';
  String get resumeFocus => isArabic ? 'كمّل الجلسة' : 'Resume';
  String get pauseFocus => isArabic ? 'وقّف مؤقت' : 'Pause';
  String get endFocus => isArabic ? 'إنهاء' : 'End';
  String get skipBreak => isArabic ? 'تخطي البريك' : 'Skip Break';
  String get startBreak => isArabic ? 'ابدأ البريك' : 'Start Break';
  String get extendFive => isArabic ? '+5 دقايق' : '+5 min';
  String get deepFocusLabel => isArabic ? 'تركيز عميق' : 'DEEP FOCUS';
  String get breakLabel => isArabic ? 'وقت الراحة' : 'BREAK TIME';
  String get readyLabel => isArabic ? 'جاهز' : 'READY';

  // Presets & Profiles
  String get presetClassic => isArabic ? 'بومودورو 25/5' : 'Classic 25/5';
  String get presetDeep => isArabic ? 'كودينج عميق 50/10' : 'Deep Code 50/10';
  String get presetExam => isArabic ? 'مذاكرة امتحان 90/20' : 'Exam 90/20';
  String get presetCustom => isArabic ? 'مخصص' : 'Custom';
  String get customTimerTitle => isArabic ? 'تخصيص وقت البومودورو' : 'Custom Pomodoro';
  String get focusMinsLabel => isArabic ? 'دقايق التركيز' : 'Focus Minutes';
  String get breakMinsLabel => isArabic ? 'دقايق البريك' : 'Break Minutes';

  // Active Task & Parking Lot
  String get activeTask => isArabic ? 'التاسك اللي شغال عليها' : 'Active Task';
  String get noActiveTask => isArabic ? 'مفيش تاسك محددة — اضغط لاختيار تاسك' : 'No task linked — tap to pick one';
  String get parkingTitle => isArabic ? 'ركن الأفكار السريعة' : 'Distraction Parking Lot';
  String get parkingHint => isArabic
      ? 'خطرلك فكرة وسط الشغل؟ ارميها هنا عشان متفتحش الموبايل...'
      : 'Random thought mid-focus? Dump it here and stay in flow...';
  String get parkingEmpty => isArabic
      ? 'فاضي! أي فكرة سريعة هتظهرلك هنا تراجعها في البريك.'
      : 'Empty! Capture stray thoughts here and review on break.';
  String get moveToTasks => isArabic ? 'حوّلها لتاسك' : 'Convert to Task';

  // Soundscapes, Spotify & Auto-Break
  String get soundTitle => isArabic ? 'صوت المطر أو Spotify مع التايمر' : 'Rain Sound & Spotify Focus Audio';
  String get soundOff => isArabic ? 'صامت' : 'Off';
  String get soundBrown => isArabic ? 'ضوضاء هادية' : 'Brown Noise';
  String get soundRain => isArabic ? 'صوت مطر' : 'Rain Sound';
  String get soundDrone => isArabic ? 'تركيز عميق' : 'Deep Drone';
  String get autoStartBreakLabel => isArabic ? 'تشغيل البريك أوتوماتيك بعد الجلسة' : 'Auto-start break when focus ends';
  String get autoStartFocusLabel => isArabic ? 'تشغيل الجلسة أوتوماتيك بعد البريك' : 'Auto-start focus when break ends';
  String get spotifyTitle => isArabic ? 'قوائم Spotify للمذاكرة' : 'Spotify Study Playlists';
  String get spotifyAutoLabel => isArabic ? 'شغّل البلاي ليست أوتوماتيك مع التايمر' : 'Auto-launch Spotify when focus starts';
  String get addSpotifyBtn => isArabic ? 'إضافة Playlist' : 'Add Playlist';
  String get spotifyNameHint => isArabic ? 'اسم القائمة (مثلاً: Lo-Fi Coding)' : 'Playlist Name (e.g. Lo-Fi Coding)';
  String get spotifyUrlHint => isArabic ? 'لينك Spotify (https://open.spotify.com/playlist/...)' : 'Spotify URL or spotify:playlist:... URI';
  String get playNow => isArabic ? 'تشغيل الآن' : 'Play Now';
  String get mediaPlayPause => isArabic ? 'تشغيل / إيقاف Spotify' : 'Play / Pause Media';

  // Samsung Notes Bridge & Live Tab Canvas
  String get notesTitle => isArabic ? 'ربط Samsung Notes وسبورة التابلت الحية' : 'Samsung Notes Bridge & Live Tab Canvas';
  String get notesSubtitle => isArabic
      ? 'اعمل Share من Samsung Notes لـ مُنجِز (PDF أو صورة) أو ارسم بقلم S-Pen على السبورة الحية وهتشوفه لايف على اللابتوب!'
      : 'Share from Samsung Notes to Mongez (PDF/Image) or draw live with S-Pen — synced straight to your Windows 11 laptop.';
  String get liveCanvasTab => isArabic ? 'سبورة S-Pen الحية' : 'Live S-Pen Canvas';
  String get samsungBridgeTab => isArabic ? 'ملفات Samsung Notes' : 'Samsung Notes Files';
  String get newNoteBtn => isArabic ? 'صفحة جديدة' : 'New Page';
  String get importFileBtn => isArabic ? 'استيراد من Samsung Notes' : 'Import Samsung Note File';
  String get watchedFolderLabel => isArabic ? 'مجلد المزامنة التلقائية (Samsung Notes Export)' : 'Auto-Sync Export Folder (Samsung Notes)';
  String get watchFolderHint => isArabic ? 'مسار المجلد (مثلاً /storage/emulated/0/Documents/SamsungNotes)' : 'Folder path (e.g. Documents/SamsungNotes)';
  String get clearCanvas => isArabic ? 'مسح السبورة' : 'Clear Ink';
  String get undoStroke => isArabic ? 'تراجع' : 'Undo';
  String get openExternally => isArabic ? 'فتح الملف' : 'Open File';

  // Tasks & Habits
  String get tasksTitle => isArabic ? 'مهام وتاسكات يومك' : "Today's Engineering Tasks";
  String get addTaskHint => isArabic
      ? 'ضيف تاسك جديدة (مثلاً: حل شيت OS #CSE)...'
      : 'Add a task (e.g. Implement RB-Tree Lab #CSE)...';
  String get addBtn => isArabic ? 'إضافة' : 'Add';
  String get filterAll => isArabic ? 'الكل' : 'All';
  String get filterActive => isArabic ? 'شغال' : 'Active';
  String get filterDone => isArabic ? 'خلصت' : 'Done';
  String get focusOnThis => isArabic ? 'ركز عليها' : 'Focus';
  String get activeNow => isArabic ? 'شغال عليها' : 'Active';
  String get subtasksLabel => isArabic ? 'خطوات فرعية' : 'Subtasks';
  String get addSubtaskHint => isArabic ? 'ضيف خطوة فرعية...' : 'Add subtask...';
  String get notesLabel => isArabic ? 'ملاحظات (Markdown)' : 'Engineering Notes';
  String get habitsTitle => isArabic ? 'روتينك اليومي' : 'Daily Routines';
  String get addHabitHint => isArabic ? 'ضيف عادة يومية (مثلاً: جيم، مراجعة 30 دقيقة)...' : 'Add daily habit...';
  String get timelineTitle => isArabic ? 'جدول النهاردة (Time Blocks)' : "Today's Time-Blocking";
  String get estPomodoros => isArabic ? 'جلسات متوقعة' : 'Est. Pomodoros';
  String get priorityLabel => isArabic ? 'الأولوية' : 'Priority';
  String get tagLabel => isArabic ? 'التصنيف' : 'Tag';
  String get timeSlotLabel => isArabic ? 'الوقت' : 'Time Slot';
  String get saveBtn => isArabic ? 'حفظ' : 'Save';
  String get cancelBtn => isArabic ? 'إلغاء' : 'Cancel';
  String get deleteBtn => isArabic ? 'مسح' : 'Delete';

  // Phone Shield & Notifications
  String get shieldTitle => isArabic ? 'التحكم في إشعارات الموبايل' : 'Remote Phone & Notification Shield';
  String get shieldSubtitle => isArabic
      ? 'اقفل إشعارات أي أبلكيشن من هنا أو من اللابتوب.. وكل حاجة محجوزة في الأمان.'
      : 'Silence & quarantine notifications per app locally or remotely from your laptop.';
  String get dndToggle => isArabic ? 'وضع عدم الإزعاج (DND)' : 'Do Not Disturb (DND)';
  String get pickupShieldToggle => isArabic ? 'حماية ضد مسك الموبايل' : 'Anti-Pickup App Shield';
  String get muted => isArabic ? 'مقفول' : 'Muted';
  String get allowed => isArabic ? 'مسموح' : 'Allowed';
  String get vipBadge => isArabic ? 'مهم VIP' : 'VIP';
  String get quarantineTitle => isArabic ? 'صندوق الانتظار' : 'Quarantine Box';
  String get quarantineSubtitle => isArabic
      ? 'الإشعارات اللي اتمنعت عشان متتشتتش — شوفها في البريك براحتك'
      : 'Intercepted notifications held safely until your break';
  String get quarantineEmpty => isArabic
      ? 'صندوق الانتظار فاضي — تركيزك عالي النهاردة!'
      : 'Quarantine box is clean — zero unread interceptions.';
  String get clearQuarantine => isArabic ? 'شفتهم خلاص' : 'Mark All Read';
  String get vipKeywordsTitle => isArabic ? 'كلمات وأسماء VIP (بتعدّي دايماً)' : 'VIP Bypass Keywords & Contacts';
  String get vipKeywordsHint => isArabic ? 'مثلاً: ماما, بابا, OTP, عاجل, دكتور' : 'e.g. Mom, Dad, OTP, urgent';
  String get refreshApps => isArabic ? 'تحديث قائمة التطبيقات' : 'Sync Installed Apps';
  String get searchAppsHint => isArabic ? 'دوّر على تطبيق...' : 'Search installed apps...';
  String get muteAllSocial => isArabic ? 'اقفل السوشيال كلها' : 'Mute All Social';
  String get allowAllApps => isArabic ? 'افتح الكل' : 'Allow All';
  String get androidPermsTitle => isArabic ? 'صلاحيات الأندرويد للتحكم الحقيقي' : 'Android Native Control Permissions';
  String get permNotifListener => isArabic ? 'قراءة وحجز الإشعارات (Notification Access)' : 'Notification Listener Access';
  String get permDnd => isArabic ? 'التحكم في عدم الإزعاج (DND Policy)' : 'Do Not Disturb Policy Access';
  String get permUsage => isArabic ? 'حماية فتح التطبيقات (Usage Access)' : 'Usage Stats (App Lock Detection)';
  String get permOverlay => isArabic ? 'الظهور فوق التطبيقات (قفل السوشيال ميديا)' : 'Appear on Top (Redirect Social Apps to Vault)';
  String get permExactAlarm => isArabic ? 'المنبّهات الدقيقة (Alarms & Reminders)' : 'Exact Alarms & Reminders (Android 14+)';
  String get permBattery => isArabic ? 'استثناء البطارية (عدم الإيقاف في سامسونج)' : 'Unrestricted Battery (Samsung Never Sleep)';
  String get lanEncryptedBadge => isArabic ? 'تشفير AES-256-GCM مفعّل' : 'AES-256-GCM Encrypted';
  String get tapDialHint => isArabic ? 'دوس على الدايرة للتشغيل / الإيقاف' : 'Tap dial to Start / Pause';
  String get quickTaskHint => isArabic ? 'إضافة تاسك سريعة...' : 'Quick add task...';
  String get permGranted => isArabic ? 'مفعّلة ✓' : 'Granted ✓';
  String get waVipTab => isArabic ? 'واتساب VIP' : 'WhatsApp VIP';
  String get waVipTitle => isArabic ? 'محادثات واتساب المهمة (بدون فتح واتساب)' : 'VIP WhatsApp Chats (Read Inside Mongez)';
  String get waVipHint => isArabic ? 'اسم الشخص أو الجروب بالظبط (مثلاً: ماما، أحمد، CSE)' : 'Exact WhatsApp contact or group name (e.g. Mom, CSE)';
  String get waVipEmpty => isArabic
      ? 'ضيف أسماء الأشخاص أو الجروبات المهمة فوق — أول ما يبعتوا رسالة على واتساب هتظهرلك هنا مباشرة وتقدر ترد عليهم بدون ما تفتح واتساب!'
      : 'Add important WhatsApp contacts/groups above — incoming messages appear cleanly right here with direct reply, without ever opening WhatsApp!';
  String get waReplyHint => isArabic ? 'اكتب رد سريع...' : 'Write quick reply...';
  String get accentColorLabel => isArabic ? 'اللون الأساسي (Accent Color)' : 'Accent Color';
  String get cornerStyleLabel => isArabic ? 'استدارة الحواف (Corner Radius)' : 'Corner Roundness';
  String get cornerSharp => isArabic ? 'حاد هندسي' : 'Sharp';
  String get cornerBalanced => isArabic ? 'متوازن' : 'Balanced';
  String get cornerSoft => isArabic ? 'ناعم دائري' : 'Soft';
  String get textScaleLabel => isArabic ? 'حجم الخط والواجهة' : 'UI Text Size';
  String get ambientEffectLabel => isArabic ? 'خلفية الإضاءة / الشبكة النقطية' : 'Ambient Glow / Dot-Matrix Backdrop';
  String get widgetsGuideTitle => isArabic ? '4 ويدجتس جديدة للشاشة الرئيسية (Android Widgets)' : '4 Shaped Android Home Screen Widgets';
  String get widgetsGuideBody => isArabic
      ? 'دوس مطوّل على الشاشة الرئيسية في موبايلك أو الـ Samsung Tab → Widgets → مُنجِز: هتلاقي (1) كبسولة البومودورو بتحكم مباشر، (2) ويدجت Bento المهام، (3) قطرة التركيز الزجاجية 2×2، (4) ويدجت السلسلة وواتساب VIP!'
      : 'Long-press your Android / Samsung Tab home screen → Widgets → Mongez to pin all 4 shaped widgets: Aura Focus Pill, 1+2 Bento Tasks, 2×2 Liquid-Glass Droplet Orb, and Streak + VIP WhatsApp!';
  String get liveDropSection => isArabic ? 'كبسولة التايمر العايمة على الشاشة (Live Drop)' : 'Samsung Floating "Live Drop" Capsule';
  String get liveDropToggle => isArabic ? 'إظهار الكبسولة العايمة فوق التطبيقات أثناء التايمر' : 'Show floating timer capsule over any app';
  String get dropDroplet => isArabic ? 'قطرة زجاجية' : 'Liquid Droplet';
  String get dropAuraPill => isArabic ? 'كبسولة Aura' : 'Aura Pill';
  String get dropBottomDome => isArabic ? 'قبة مضيئة' : 'Glowing Dome';
  String get clockAuraBento => isArabic ? 'Bento Aura' : 'Aura Bento';
  String get clockLiquidRing => isArabic ? 'دايرة زجاجية' : 'Liquid Ring';
  String get clockFlip => isArabic ? 'ساعة Flip' : 'Flip Clock';
  String get flowOvertimeLabel => isArabic ? 'وضع الانغماس (Flow Overtime) — كمّل تركيز بعد 00:00' : 'Flow State Overtime — keep counting bonus focus after 00:00';
  String get flowOvertimeActive => isArabic ? 'انغماس إضافي ✨' : 'FLOW OVERTIME ✨';
  String get finishAndBreak => isArabic ? 'إنهاء وابدأ البريك' : 'Finish & Take Break';
  String get peakHoursTitle => isArabic ? 'أفضل ساعات تركيزك (Peak Hours)' : 'Peak Deep-Work Hours';
  String get permGrantBtn => isArabic ? 'تفعيل' : 'Grant';
  String get windowsRemoteNotice => isArabic
      ? 'أنت على Windows 11 — أي تغيير بتعمله هنا بيتبعت فوراً لموبايلك الأندرويد المتوصل!'
      : 'Running on Windows 11 — toggles here sync instantly to your paired Android phone!';

  // Phone Vault & Anti-Pickup
  String get vaultModeBtn => isArabic ? 'وضع إبعاد الموبايل' : 'Phone Vault Screen';
  String get vaultHeading => isArabic ? 'الموبايل في الأمان 🔒' : 'Phone Vault Active 🔒';
  String get vaultBody => isArabic
      ? 'سيب الموبايل يا هندسة وكمّل شغلك على اللابتوب أو التابلت! إحنا ماسكينلك كل الإشعارات في صندوق الانتظار.'
      : 'Leave the phone aside, Engineer! Stay focused on your Laptop or Tablet — notifications are safely quarantined.';
  String get nudgeTitle => isArabic ? 'سيب الموبايل يا هندسة!' : 'Hands Off the Phone, Engineer!';
  String get nudgeAction => isArabic ? 'عندك حق — راجع لشغلي 💪' : 'Back to Deep Work 💪';
  String get emergencyExit => isArabic ? 'خروج طارئ (دوس مطوّل 3 ثواني)' : 'Emergency Override (Hold 3s)';
  String get deskModeBtn => isArabic ? 'وضع شاشة التابلت' : 'Tablet Desk Mode';

  // Analytics
  String get statsTitle => isArabic ? 'إحصائيات الإنجاز الهندسي' : 'Engineering Productivity Metrics';
  String get fayeqScore => isArabic ? 'نسبة الإنجاز اليوم' : 'Daily Mongez Score';
  String get deepHoursToday => isArabic ? 'تركيز النهاردة' : 'Deep Work Today';
  String get totalBlocked => isArabic ? 'إشعارات اتمنعت' : 'Alerts Quarantined';
  String get streakDays => isArabic ? 'سلسلة الأيام' : 'Focus Streak';
  String get heatmapTitle => isArabic ? 'خريطة الإنجاز (آخر 12 أسبوع)' : '12-Week Deep Work Heatmap';
  String get tagBreakdown => isArabic ? 'توزيع الوقت حسب المشروع / المادة' : 'Focus Time by Project / Tag';
  String get recentSessions => isArabic ? 'آخر جلسات التركيز المحفوظة' : 'Recent Persisted Focus Sessions';
  String get noSessionsYet => isArabic
      ? 'لسه مفيش جلسات مكتملة — ابدأ أول جلسة وهتتسجل هنا للأبد في قاعدة البيانات!'
      : 'No completed sessions yet — finish your first block and it will persist in SQLite!';

  // Devices & LAN Sync
  String get devicesTitle => isArabic ? 'ربط أجهزتك الخاصة (LAN Sync)' : 'Private Device Mesh (LAN Sync)';
  String get devicesSubtitle => isArabic
      ? 'اربط الموبايل والتابلت واللابتوب على نفس الواي فاي بـ QR Code أو كود الربط — بدون سيرفرات خارجية وبخصوصية 100%.'
      : 'Pair your Android Phone, Tablet, and Windows 11 Laptop on the same Wi-Fi via QR or Pairing Code — 100% private.';
  String get thisDevice => isArabic ? 'الجهاز الحالي' : 'This Device';
  String get deviceRoleLabel => isArabic ? 'دور الجهاز' : 'Device Role';
  String get roleLaptop => isArabic ? 'لابتوب الشغل (التحكم الرئيسي)' : 'Working Laptop (Command)';
  String get roleTablet => isArabic ? 'تابلت المكتب (شاشة مساعدة)' : 'Working Tablet (Desk Companion)';
  String get rolePhone => isArabic ? 'الموبايل (تحت الحماية)' : 'Phone (Vaulted / Controlled)';
  String get serverRunning => isArabic ? 'سيرفر الربط شغال' : 'Sync Hub Active';
  String get startHub => isArabic ? 'تشغيل الربط المحلي' : 'Start Sync Hub';
  String get scanOrConnect => isArabic ? 'اربط بجهاز تاني (اللابتوب / الموبايل)' : 'Connect to Another Device';
  String get ipHint => isArabic ? 'عنوان الـ IP (مثلاً 192.168.1.5)' : 'Host IP (e.g. 192.168.1.5)';
  String get pinHint => isArabic ? 'كود الربط (6 أرقام)' : 'Pairing PIN (6 digits)';
  String get connectBtn => isArabic ? 'اتصال ومزامنة' : 'Pair & Sync';
  String get discoveredDevices => isArabic ? 'أجهزة مُنجِز على نفس الشبكة' : 'Discovered Mongez Devices on Wi-Fi';
  String get pairedDevicesTitle => isArabic ? 'الأجهزة المربوطة' : 'Paired Devices';
  String get noPairedYet => isArabic
      ? 'مفيش أجهزة مربوطة لسه — افتح مُنجِز على الجهاز التاني واعمل سكان أو دخل الـ IP والكود.'
      : 'No paired devices yet — open Mongez on your other device and pair via QR or IP + PIN.';

  // Settings & Data Ownership
  String get settingsTitle => isArabic ? 'الإعدادات والتحكم الكامل' : 'Settings & Full Control';
  String get appearanceSection => isArabic ? 'المظهر والشكل (Appearance)' : 'Appearance & Visual Style';
  String get visualStyleLabel => isArabic ? 'ستايل التصميم' : 'Design Style';
  String get styleWarmZen => isArabic ? 'Warm Zen Studio (دافي وهادي)' : 'Warm Zen Studio (Warm & Calm)';
  String get styleObsidian => isArabic ? 'Aura Liquid Glass (زجاجي نيون)' : 'Aura Liquid Glass (Bento & Halo)';
  String get styleHardware => isArabic ? 'Tactile Kinetic (هندسي جريء)' : 'Tactile Kinetic (Hardware & Pop)';
  String get languageLabel => isArabic ? 'اللغة' : 'Language';
  String get themeLabel => isArabic ? 'الوضع (داكن / فاتح)' : 'Theme Mode';
  String get darkMode => isArabic ? 'الوضع الداكن (مهندسين)' : 'Dark Mode';
  String get lightMode => isArabic ? 'الوضع الفاتح' : 'Light Mode';
  String get dataSection => isArabic ? 'قاعدة البيانات والنسخ الاحتياطي (SQLite)' : 'Real Database & Backup (SQLite)';
  String get exportJson => isArabic ? 'تصدير نسخة احتياطية (JSON)' : 'Export Full Backup (JSON)';
  String get importJson => isArabic ? 'استرجاع نسخة احتياطية' : 'Restore Backup (JSON)';
  String get dbPathLabel => isArabic ? 'مسار قاعدة البيانات الحقيقية' : 'SQLite Database File Path';
  String get shareFriendsTitle => isArabic ? 'شارك مُنجِز مع صحابك' : 'Share Mongez With Friends';
  String get shareFriendsBody => isArabic
      ? 'مُنجِز بيشتغل محلياً بدون اشتراكات! ابعتلهم ملف الـ APK للأندرويد وملف Windows 11 وهيربطوا أجهزتهم في ثواني.'
      : 'Mongez runs privately with zero lock-in! Share the Android APK and Windows 11 bundle so friends can pair their own devices instantly.';

  // Pomodoro Alarm System
  String get alarmTitle => isArabic ? 'منبّه البومودورو' : 'Pomodoro Alarm';
  String get alarmEnabledLabel => isArabic ? 'تفعيل المنبّه عند انتهاء الجلسة أو البريك' : 'Ring alarm when focus or break ends';
  String get alarmVibrateLabel => isArabic ? 'اهتزاز الموبايل مع المنبّه' : 'Vibrate phone with alarm';
  String get alarmToneLabel => isArabic ? 'نغمة المنبّه' : 'Alarm Tone';
  String get toneZenBell => isArabic ? 'جرس هادي (Warm Zen)' : 'Zen Singing Bell';
  String get toneClassic => isArabic ? 'جرس منبّه كلاسيك' : 'Classic Bell Alarm';
  String get toneDigital => isArabic ? 'منبّه رقمي قوي' : 'Digital Pulse';
  String get toneSystem => isArabic ? 'منبّه الموبايل الرسمي (يكسر الصامت)' : 'Phone System Alarm (Bypasses Silent)';
  String get testAlarmBtn => isArabic ? 'جرّب صوت المنبّه' : 'Test Alarm';
  String get stopAlarmBtn => isArabic ? 'إيقاف المنبّه' : 'Stop Alarm';
  String get snoozeFiveBtn => isArabic ? 'غفوة +5 دقايق' : 'Snooze +5m';
  String get alarmFocusDoneTitle => isArabic ? 'عاش يا هندسة! خلّصت الجلسة' : 'Focus Block Complete!';
  String get alarmFocusDoneBody => isArabic ? 'قوم افرد ضهرك وريّح عينك — وقت البريك بدأ.' : 'Great deep work! Time to recharge on your break.';
  String get alarmBreakDoneTitle => isArabic ? 'البريك خلص — يلا نرجع ننجز!' : 'Break Over — Back to Flow!';
  String get alarmBreakDoneBody => isArabic ? 'جاهز نكمّل الجلسة الجاية بتركيز عالي؟' : 'Ready to jump back into your next focus block?';
  String get studyAlarmsTitle => isArabic ? 'منبّهات يومية للمذاكرة' : 'Daily Study Alarms';
  String get addStudyAlarmBtn => isArabic ? 'إضافة منبّه' : 'Add Alarm';

  // Command Palette
  String get cmdPlaceholder => isArabic
      ? 'اكتب أمر سريع: ابدأ تركيز، اقفل السوشيال، تاسك جديدة، تغيير اللغة...'
      : 'Type command: start focus, mute social, new task, switch language...';
  String get miniHudLabel => isArabic ? 'الوضع المصغّر العايم' : 'Mini Floating HUD';
}
