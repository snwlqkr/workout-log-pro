import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ko_KR', null);
  runApp(const WorkoutApp());
}

// ── 데이터 모델 ──────────────────────────────────────
class Exercise {
  String name;
  String weight;
  String reps;
  int restSeconds;
  bool isCompleted;

  Exercise(
    this.name,
    this.weight,
    this.reps, {
    this.restSeconds = 60,
    this.isCompleted = false,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'weight': weight,
    'reps': reps,
    'restSeconds': restSeconds,
    'isCompleted': isCompleted,
  };

  factory Exercise.fromJson(Map<String, dynamic> json) => Exercise(
    json['name'] ?? '',
    json['weight'] ?? '0',
    json['reps'] ?? '0',
    restSeconds: json['restSeconds'] ?? 60,
    isCompleted: json['isCompleted'] ?? false,
  );
}

// ── 디자인 토큰 ──────────────────────────────────────
class T {
  static const bg = Color(0xFFF9F9F9);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFEEEEEE);
  static const ink = Color(0xFF111111);
  static const sub = Color(0xFF888888);
  static const green = Color(0xFF34C759);
  static const red = Color(0xFFFF3B30);
  static const blue = Color(0xFF0A84FF);

  static BoxDecoration card({Color? color, BorderRadius? radius}) =>
      BoxDecoration(
        color: color ?? surface,
        borderRadius: radius ?? BorderRadius.circular(16),
        border: Border.all(color: border),
      );
}

// ── 앱 루트 ─────────────────────────────────────────
class WorkoutApp extends StatelessWidget {
  const WorkoutApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Workout Log',
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: T.bg,
        colorScheme: const ColorScheme.light(
          primary: T.ink,
          surface: T.surface,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: T.bg,
          foregroundColor: T.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: T.ink,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: T.bg,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: T.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: T.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: T.ink, width: 1.5),
          ),
          labelStyle: const TextStyle(color: T.sub, fontSize: 14),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: T.surface,
          selectedItemColor: T.ink,
          unselectedItemColor: T.sub,
          selectedLabelStyle: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: TextStyle(fontSize: 11),
          type: BottomNavigationBarType.fixed,
          elevation: 0,
        ),
      ),
      home: const MainScreen(),
    );
  }
}

// ── 메인 화면 ────────────────────────────────────────
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _idx = 0;
  Map<DateTime, List<Exercise>> _events = {};
  double _height = 175.0, _weight = 70.0;
  String _gender = 'Male';
  bool _isLoading = true;

  // 휴식 타이머
  int _restTime = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // ── [수정 1] DateTime 키 정규화: 시간 제거 후 저장/로드 ──
  static DateTime _dateKey(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final eventsString = prefs.getString('events');

    Map<DateTime, List<Exercise>> loaded = {};
    if (eventsString != null) {
      try {
        final Map<String, dynamic> jsonMap = jsonDecode(eventsString);
        jsonMap.forEach((key, value) {
          // [수정 1] parse 후 _dateKey로 정규화하여 시간 정보 제거
          final dt = _dateKey(DateTime.parse(key));
          final list = (value as List)
              .map((e) => Exercise.fromJson(e as Map<String, dynamic>))
              .toList();
          loaded[dt] = list;
        });
      } catch (_) {
        // 파싱 실패 시 빈 맵으로 시작
      }
    }

    if (mounted) {
      setState(() {
        _height = prefs.getDouble('height') ?? 175.0;
        _weight = prefs.getDouble('weight') ?? 70.0;
        _gender = prefs.getString('gender') ?? 'Male';
        _events = loaded;
        _isLoading = false;
      });
    }
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('height', _height);
    await prefs.setDouble('weight', _weight);
    await prefs.setString('gender', _gender);

    // [수정 1] 날짜만 저장 (시간 없는 ISO 문자열: "2024-03-12")
    final Map<String, dynamic> jsonMap = {};
    _events.forEach((key, value) {
      final dateOnly =
          '${key.year}-${key.month.toString().padLeft(2, '0')}-${key.day.toString().padLeft(2, '0')}';
      jsonMap[dateOnly] = value.map((e) => e.toJson()).toList();
    });
    await prefs.setString('events', jsonEncode(jsonMap));
  }

  void _startTimer(int seconds) {
    if (seconds <= 0) return;
    _timer?.cancel();
    setState(() => _restTime = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_restTime > 0) {
        setState(() => _restTime--);
      } else {
        t.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: T.ink)),
      );
    }

    final screens = [
      CalendarTab(
        events: _events,
        onUpdate: () {
          setState(() {});
          _saveData();
        },
        onStartTimer: _startTimer,
      ),
      AnalyticsTab(events: _events),
      ProfileTab(
        height: _height,
        weight: _weight,
        gender: _gender,
        onSave: (h, w, g) {
          setState(() {
            _height = h;
            _weight = w;
            _gender = g;
          });
          _saveData();
        },
      ),
    ];

    return Scaffold(
      body: screens[_idx],
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 휴식 타이머 바
          if (_restTime > 0)
            Container(
              color: T.ink,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
              child: Row(
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    '휴식 중...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${(_restTime ~/ 60).toString().padLeft(2, '0')}:'
                    '${(_restTime % 60).toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      color: T.green,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: () {
                      _timer?.cancel();
                      setState(() => _restTime = 0);
                    },
                    child: const Icon(
                      Icons.close,
                      color: Colors.white54,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),

          Container(
            decoration: const BoxDecoration(
              color: T.surface,
              border: Border(top: BorderSide(color: T.border)),
            ),
            child: BottomNavigationBar(
              currentIndex: _idx,
              onTap: (i) => setState(() => _idx = i),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.calendar_today_outlined),
                  activeIcon: Icon(Icons.calendar_today),
                  label: '기록',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.bar_chart_outlined),
                  activeIcon: Icon(Icons.bar_chart),
                  label: '통계',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline),
                  activeIcon: Icon(Icons.person),
                  label: '내 정보',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════
// TAB 1 — 달력 & 운동 기록
// ════════════════════════════════════════════
class CalendarTab extends StatefulWidget {
  final Map<DateTime, List<Exercise>> events;
  final VoidCallback onUpdate;
  final Function(int) onStartTimer;
  const CalendarTab({
    super.key,
    required this.events,
    required this.onUpdate,
    required this.onStartTimer,
  });
  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  DateTime _sel = DateTime.now();
  DateTime _foc = DateTime.now();

  DateTime get _selKey => DateTime(_sel.year, _sel.month, _sel.day);

  List<Exercise> _dayList(DateTime d) =>
      widget.events[DateTime(d.year, d.month, d.day)] ?? [];

  // 과거 기록에서 종목 이름 수집 (자동완성)
  List<String> get _recentNames {
    final names = <String>{};
    for (final list in widget.events.values) {
      for (final e in list) {
        names.add(e.name);
      }
    }
    return names.toList();
  }

  // 휴식시간 포맷 (공통 헬퍼)
  static String fmtRest(int sec) {
    if (sec == 0) return '없음';
    if (sec < 60) return '$sec초';
    final m = sec ~/ 60;
    final s = sec % 60;
    return s == 0 ? '$m분' : '$m분 ${s}초';
  }

  @override
  Widget build(BuildContext context) {
    final list = _dayList(_sel);
    final volume = list
        .fold(
          0.0,
          (sum, e) =>
              sum +
              (double.tryParse(e.weight) ?? 0) * (int.tryParse(e.reps) ?? 0),
        )
        .toInt();
    final done = list.where((e) => e.isCompleted).length;
    final progress = list.isEmpty ? 0.0 : done / list.length;

    return Scaffold(
      backgroundColor: T.bg,
      appBar: AppBar(
        title: const Text('운동 일지'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${_sel.month}월 ${_sel.day}일',
                style: const TextStyle(
                  fontSize: 13,
                  color: T.sub,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          // 달력
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Container(
                decoration: T.card(radius: BorderRadius.circular(20)),
                child: TableCalendar(
                  locale: 'ko_KR',
                  firstDay: DateTime.utc(2020, 1, 1),
                  lastDay: DateTime.utc(2030, 12, 31),
                  focusedDay: _foc,
                  calendarStyle: CalendarStyle(
                    outsideDaysVisible: false,
                    defaultTextStyle: const TextStyle(
                      fontSize: 13,
                      color: T.ink,
                    ),
                    weekendTextStyle: const TextStyle(
                      fontSize: 13,
                      color: T.sub,
                    ),
                    todayDecoration: BoxDecoration(
                      border: Border.all(color: T.ink, width: 1.5),
                      shape: BoxShape.circle,
                    ),
                    todayTextStyle: const TextStyle(
                      fontSize: 13,
                      color: T.ink,
                      fontWeight: FontWeight.w600,
                    ),
                    selectedDecoration: const BoxDecoration(
                      color: T.ink,
                      shape: BoxShape.circle,
                    ),
                    selectedTextStyle: const TextStyle(
                      fontSize: 13,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                    markerDecoration: const BoxDecoration(
                      color: T.green,
                      shape: BoxShape.circle,
                    ),
                    markerSize: 4,
                    markersMaxCount: 1,
                    cellMargin: const EdgeInsets.all(4),
                  ),
                  headerStyle: const HeaderStyle(
                    formatButtonVisible: false,
                    titleCentered: true,
                    titleTextStyle: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: T.ink,
                    ),
                    leftChevronIcon: Icon(
                      Icons.chevron_left,
                      color: T.sub,
                      size: 20,
                    ),
                    rightChevronIcon: Icon(
                      Icons.chevron_right,
                      color: T.sub,
                      size: 20,
                    ),
                    headerPadding: EdgeInsets.symmetric(vertical: 8),
                  ),
                  daysOfWeekStyle: const DaysOfWeekStyle(
                    weekdayStyle: TextStyle(
                      fontSize: 11,
                      color: T.sub,
                      fontWeight: FontWeight.w500,
                    ),
                    weekendStyle: TextStyle(
                      fontSize: 11,
                      color: T.sub,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  selectedDayPredicate: (d) => isSameDay(_sel, d),
                  onDaySelected: (s, f) => setState(() {
                    _sel = s;
                    _foc = f;
                  }),
                  eventLoader: _dayList,
                ),
              ),
            ),
          ),

          // 요약 바
          if (list.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: T.card(),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _Chip(label: '볼륨 ${volume}kg', color: T.ink),
                          const SizedBox(width: 8),
                          _Chip(
                            label: '$done / ${list.length} 완료',
                            color: progress == 1.0 ? T.green : T.sub,
                          ),
                          const Spacer(),
                          Text(
                            '${(progress * 100).toInt()}%',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: T.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 4,
                          backgroundColor: T.border,
                          valueColor: AlwaysStoppedAnimation(
                            progress == 1.0 ? T.green : T.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 운동 목록
          list.isEmpty
              ? SliverToBoxAdapter(child: _EmptyDay())
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (ctx, i) => _ExCard(
                        ex: list[i],
                        fmtRest: fmtRest,
                        onToggle: () {
                          setState(
                            () => list[i].isCompleted = !list[i].isCompleted,
                          );
                          // [수정] 완료 체크 시 해당 종목의 휴식 타이머 시작
                          if (list[i].isCompleted && list[i].restSeconds > 0) {
                            widget.onStartTimer(list[i].restSeconds);
                          }
                          widget.onUpdate();
                        },
                        onDelete: () => _confirmDelete(list, i),
                      ),
                      childCount: list.length,
                    ),
                  ),
                ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showDialog(
          context: context,
          useSafeArea: false, // 키보드 위로 다이얼로그가 이동할 수 있도록
          builder: (_) => _AddExerciseDialog(
            recentNames: _recentNames,
            onSave: (name, sets, rest) {
              setState(() {
                widget.events[_selKey] ??= [];
                for (final s in sets) {
                  widget.events[_selKey]!.add(
                    Exercise(
                      name,
                      s.weight.text,
                      s.reps.text,
                      restSeconds: rest,
                    ),
                  );
                }
              });
              widget.onUpdate();
            },
          ),
        ),
        backgroundColor: T.ink,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Icon(Icons.add, size: 24),
      ),
    );
  }

  void _confirmDelete(List<Exercise> list, int i) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: T.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '삭제',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: T.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "'${list[i].name}'을(를) 삭제할까요?",
                style: const TextStyle(fontSize: 14, color: T.sub, height: 1.5),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('취소', style: TextStyle(color: T.sub)),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () {
                      setState(() => list.removeAt(i));
                      widget.onUpdate();
                      Navigator.pop(ctx);
                    },
                    child: const Text(
                      '삭제',
                      style: TextStyle(
                        color: T.red,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 운동 카드 ──────────────────────────────────────
class _ExCard extends StatelessWidget {
  final Exercise ex;
  final VoidCallback onToggle, onDelete;
  final String Function(int) fmtRest;

  const _ExCard({
    required this.ex,
    required this.onToggle,
    required this.onDelete,
    required this.fmtRest,
  });

  @override
  Widget build(BuildContext context) {
    final vol =
        ((double.tryParse(ex.weight) ?? 0) * (int.tryParse(ex.reps) ?? 0))
            .toInt();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: T.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: ex.isCompleted ? T.green.withOpacity(0.4) : T.border,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: ex.isCompleted ? T.ink : Colors.transparent,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: ex.isCompleted ? T.ink : T.border,
                    width: 1.5,
                  ),
                ),
                child: ex.isCompleted
                    ? const Icon(Icons.check, color: Colors.white, size: 14)
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ex.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: T.ink,
                        decoration: ex.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                        decorationColor: T.sub,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          '${ex.weight}kg · ${ex.reps}회 · 볼륨 ${vol}kg',
                          style: const TextStyle(fontSize: 12, color: T.sub),
                        ),
                        // [수정 8] fmtRest 적용 (90초 → 1분 30초)
                        if (ex.restSeconds > 0) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 5),
                            child: Text('·', style: TextStyle(color: T.border)),
                          ),
                          const Icon(
                            Icons.timer_outlined,
                            size: 11,
                            color: T.sub,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            fmtRest(ex.restSeconds),
                            style: const TextStyle(fontSize: 11, color: T.sub),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.more_horiz, color: T.sub, size: 20),
                onPressed: onDelete,
                splashRadius: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyDay extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 40),
      decoration: T.card(),
      child: const Column(
        children: [
          Icon(Icons.add_circle_outline, size: 32, color: T.border),
          SizedBox(height: 10),
          Text(
            '아직 기록이 없어요',
            style: TextStyle(
              fontSize: 14,
              color: T.sub,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 4),
          Text(
            '+ 버튼으로 운동을 추가해보세요',
            style: TextStyle(fontSize: 12, color: T.border),
          ),
        ],
      ),
    ),
  );
}

// ════════════════════════════════════════════
// TAB 2 — 주간 통계
// ════════════════════════════════════════════
class AnalyticsTab extends StatelessWidget {
  final Map<DateTime, List<Exercise>> events;
  const AnalyticsTab({super.key, required this.events});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final List<int> volumes = [];
    final List<String> days = [];
    int maxVol = 1;

    for (int i = 6; i >= 0; i--) {
      final date = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: i));
      final list = events[date] ?? [];
      final vol = list.fold(
        0,
        (sum, e) =>
            sum +
            ((double.tryParse(e.weight) ?? 0) * (int.tryParse(e.reps) ?? 0))
                .toInt(),
      );
      volumes.add(vol);
      days.add('${date.month}/${date.day}');
      if (vol > maxVol) maxVol = vol;
    }

    final totalVol = volumes.fold(0, (a, b) => a + b);
    final workoutDays = volumes.where((v) => v > 0).length;

    return Scaffold(
      backgroundColor: T.bg,
      appBar: AppBar(title: const Text('주간 통계')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 볼륨 차트 카드
            Container(
              padding: const EdgeInsets.all(20),
              decoration: T.card(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '최근 7일 총 볼륨',
                    style: TextStyle(
                      fontSize: 11,
                      color: T.sub,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$totalVol',
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: T.ink,
                          letterSpacing: -1,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6, left: 4),
                        child: Text(
                          'kg',
                          style: TextStyle(fontSize: 14, color: T.sub),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // 바 차트
                  SizedBox(
                    height: 160,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: List.generate(7, (i) {
                        final ratio = volumes[i] / maxVol;
                        final isToday = i == 6;
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (volumes[i] > 0)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '${volumes[i]}',
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: T.sub,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 500),
                              width: 28,
                              height: ratio == 0
                                  ? 4
                                  : (ratio * 110).clamp(4, 110),
                              decoration: BoxDecoration(
                                color: isToday
                                    ? T.ink
                                    : T.ink.withOpacity(0.18),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              days[i],
                              style: TextStyle(
                                fontSize: 10,
                                color: isToday ? T.ink : T.sub,
                                fontWeight: isToday
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 요약 카드 2개
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: T.card(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '운동한 날',
                          style: TextStyle(
                            fontSize: 11,
                            color: T.sub,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: '$workoutDays',
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  color: T.ink,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const TextSpan(
                                text: ' / 7일',
                                style: TextStyle(fontSize: 13, color: T.sub),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: T.card(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '평균 볼륨',
                          style: TextStyle(
                            fontSize: 11,
                            color: T.sub,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: workoutDays == 0
                                    ? '0'
                                    : '${(totalVol / workoutDays).toInt()}',
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  color: T.ink,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const TextSpan(
                                text: ' kg',
                                style: TextStyle(fontSize: 13, color: T.sub),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════
// TAB 3 — 내 정보 (전체 구현)
// ════════════════════════════════════════════
class ProfileTab extends StatefulWidget {
  final double height, weight;
  final String gender;
  final Function(double, double, String) onSave;
  const ProfileTab({
    super.key,
    required this.height,
    required this.weight,
    required this.gender,
    required this.onSave,
  });
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  late TextEditingController _hc, _wc, _goalWc;
  late String _gender;

  @override
  void initState() {
    super.initState();
    _hc = TextEditingController(text: widget.height.toString());
    _wc = TextEditingController(text: widget.weight.toString());
    _goalWc = TextEditingController();
    _gender = widget.gender;
    _hc.addListener(() => setState(() {}));
    _wc.addListener(() => setState(() {}));
    _goalWc.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(ProfileTab old) {
    super.didUpdateWidget(old);
    if (old.height != widget.height) _hc.text = widget.height.toString();
    if (old.weight != widget.weight) _wc.text = widget.weight.toString();
    if (old.gender != widget.gender) setState(() => _gender = widget.gender);
  }

  @override
  void dispose() {
    _hc.dispose();
    _wc.dispose();
    _goalWc.dispose();
    super.dispose();
  }

  double get _h => double.tryParse(_hc.text) ?? widget.height;
  double get _w => double.tryParse(_wc.text) ?? widget.weight;

  double get _bmi {
    final hm = _h / 100;
    if (hm <= 0) return 0;
    return _w / (hm * hm);
  }

  double get _normalWeightMin => 18.5 * (_h / 100) * (_h / 100);
  double get _normalWeightMax => 23.0 * (_h / 100) * (_h / 100);

  (String, Color) get _bmiInfo {
    final b = _bmi;
    if (b < 18.5) return ('저체중', T.blue);
    if (b < 23) return ('정상', T.green);
    if (b < 25) return ('과체중', const Color(0xFFFF9500));
    return ('비만', T.red);
  }

  double get _bmiGaugeValue => ((_bmi - 10) / 25).clamp(0.0, 1.0);

  double? get _goalDiff {
    final g = double.tryParse(_goalWc.text);
    if (g == null) return null;
    return g - _w;
  }

  int get _tdee {
    final bmr = _gender == 'Male'
        ? 88.362 + (13.397 * _w) + (4.799 * _h) - (5.677 * 25)
        : 447.593 + (9.247 * _w) + (3.098 * _h) - (4.330 * 25);
    return (bmr * 1.55).toInt();
  }

  int get _protein => (_w * 1.6).toInt();

  @override
  Widget build(BuildContext context) {
    final (bmiLabel, bmiColor) = _bmiInfo;
    final diff = _goalDiff;

    return Scaffold(
      backgroundColor: T.bg,
      appBar: AppBar(title: const Text('내 정보')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // BMI 게이지 카드
            Container(
              padding: const EdgeInsets.all(18),
              decoration: T.card(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'BMI',
                            style: TextStyle(
                              fontSize: 11,
                              color: T.sub,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _bmi.toStringAsFixed(1),
                                style: TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w700,
                                  color: bmiColor,
                                  letterSpacing: -1,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bmiColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    bmiLabel,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: bmiColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: bmiColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.monitor_heart_outlined,
                          color: bmiColor,
                          size: 22,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  // 게이지 바
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 17,
                              child: Container(
                                height: 10,
                                color: T.blue.withOpacity(0.25),
                              ),
                            ),
                            Expanded(
                              flex: 6,
                              child: Container(
                                height: 10,
                                color: T.green.withOpacity(0.25),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Container(
                                height: 10,
                                color: const Color(
                                  0xFFFF9500,
                                ).withOpacity(0.25),
                              ),
                            ),
                            Expanded(
                              flex: 10,
                              child: Container(
                                height: 10,
                                color: T.red.withOpacity(0.25),
                              ),
                            ),
                          ],
                        ),
                      ),
                      FractionallySizedBox(
                        widthFactor: _bmiGaugeValue,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            width: 3,
                            height: 18,
                            decoration: BoxDecoration(
                              color: bmiColor,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 6),
                  Row(
                    children: const [
                      Expanded(
                        flex: 17,
                        child: Text(
                          '저체중\n~18.4',
                          style: TextStyle(fontSize: 9, color: T.sub),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Expanded(
                        flex: 6,
                        child: Text(
                          '정상\n18.5~22.9',
                          style: TextStyle(fontSize: 9, color: T.sub),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          '과체중\n23~24.9',
                          style: TextStyle(fontSize: 9, color: T.sub),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Expanded(
                        flex: 10,
                        child: Text(
                          '비만\n25~',
                          style: TextStyle(fontSize: 9, color: T.sub),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: T.bg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, size: 13, color: T.sub),
                        const SizedBox(width: 6),
                        Text(
                          '${_h.toInt()}cm 기준 표준 체중: '
                          '${_normalWeightMin.toStringAsFixed(1)}kg'
                          ' ~ ${_normalWeightMax.toStringAsFixed(1)}kg',
                          style: const TextStyle(fontSize: 12, color: T.sub),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // 칼로리 & 단백질
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: T.card(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.local_fire_department_outlined,
                              size: 15,
                              color: T.sub,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              '하루 권장 칼로리',
                              style: TextStyle(
                                fontSize: 11,
                                color: T.sub,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: '$_tdee',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: T.ink,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const TextSpan(
                                text: ' kcal',
                                style: TextStyle(fontSize: 12, color: T.sub),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          '가벼운 운동 기준',
                          style: TextStyle(fontSize: 10, color: T.border),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: T.card(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.egg_outlined,
                              size: 15,
                              color: T.sub,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              '권장 단백질',
                              style: TextStyle(
                                fontSize: 11,
                                color: T.sub,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: '$_protein',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: T.ink,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const TextSpan(
                                text: ' g',
                                style: TextStyle(fontSize: 12, color: T.sub),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          '근성장 기준 (×1.6)',
                          style: TextStyle(fontSize: 10, color: T.border),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // 목표 체중
            Container(
              padding: const EdgeInsets.all(16),
              decoration: T.card(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '목표 체중',
                    style: TextStyle(
                      fontSize: 11,
                      color: T.sub,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _goalWc,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: const TextStyle(fontSize: 14, color: T.ink),
                          decoration: const InputDecoration(
                            labelText: '목표 체중 (kg)',
                            suffixText: 'kg',
                          ),
                        ),
                      ),
                      if (diff != null) ...[
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              diff == 0
                                  ? '달성!'
                                  : '${diff > 0 ? '+' : ''}${diff.toStringAsFixed(1)}kg',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: diff == 0
                                    ? T.green
                                    : (diff < 0 ? T.red : T.blue),
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              diff == 0
                                  ? '목표 달성 🎉'
                                  : (diff < 0 ? '감량 필요' : '증량 필요'),
                              style: const TextStyle(
                                fontSize: 11,
                                color: T.sub,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  if (diff != null && diff != 0) ...[
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (ctx, _) {
                        final goalW = double.tryParse(_goalWc.text) ?? _w;
                        final minW = diff < 0 ? goalW : _w;
                        final maxW = diff < 0 ? _w : goalW;
                        final range = maxW - minW;
                        final prog = range == 0
                            ? 1.0
                            : ((_w - minW) / range).clamp(0.0, 1.0);
                        final barColor = diff < 0 ? T.red : T.blue;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${minW.toStringAsFixed(1)}kg',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: T.sub,
                                  ),
                                ),
                                Text(
                                  '${maxW.toStringAsFixed(1)}kg',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: T.sub,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: diff < 0 ? 1 - prog : prog,
                                minHeight: 8,
                                backgroundColor: T.border,
                                valueColor: AlwaysStoppedAnimation(barColor),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 24),
            const _SectionLabel('신체 정보'),
            const SizedBox(height: 10),
            _Field(ctrl: _hc, label: '키 (cm)', numeric: true),
            const SizedBox(height: 10),
            _Field(ctrl: _wc, label: '몸무게 (kg)', numeric: true),

            const SizedBox(height: 24),
            const _SectionLabel('성별'),
            const SizedBox(height: 10),
            Row(
              children: [
                _GenderBtn(
                  label: '남성',
                  selected: _gender == 'Male',
                  onTap: () => setState(() => _gender = 'Male'),
                ),
                const SizedBox(width: 10),
                _GenderBtn(
                  label: '여성',
                  selected: _gender == 'Female',
                  onTap: () => setState(() => _gender = 'Female'),
                ),
              ],
            ),

            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  final h = double.tryParse(_hc.text) ?? 175.0;
                  final w = double.tryParse(_wc.text) ?? 70.0;
                  widget.onSave(h, w, _gender);
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(_snack('저장되었습니다'));
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: T.ink,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  '저장',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GenderBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _GenderBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? T.ink : T.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? T.ink : T.border),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : T.sub,
            ),
          ),
        ),
      ),
    ),
  );
}

// ════════════════════════════════════════════
// 운동 추가 다이얼로그 (멀티 세트 + 자동완성)
// ════════════════════════════════════════════

// [수정 3] _SetData에 dispose() 추가
class _SetData {
  final TextEditingController weight = TextEditingController();
  final TextEditingController reps = TextEditingController();
  void dispose() {
    weight.dispose();
    reps.dispose();
  }
}

class _AddExerciseDialog extends StatefulWidget {
  final List<String> recentNames;
  final void Function(String name, List<_SetData> sets, int restSeconds) onSave;
  const _AddExerciseDialog({required this.recentNames, required this.onSave});

  @override
  State<_AddExerciseDialog> createState() => _AddExerciseDialogState();
}

class _AddExerciseDialogState extends State<_AddExerciseDialog> {
  final _nameCtrl = TextEditingController();
  final _setCtrl = TextEditingController(text: '3');
  final List<_SetData> _sets = [];
  int _setCount = 3;
  int _restSeconds = 60;

  static const int _restStep = 10;
  static const int _restMax = 600;

  @override
  void initState() {
    super.initState();
    _buildSets(_setCount);
    _setCtrl.addListener(_onSetCountChanged);
  }

  void _onSetCountChanged() {
    final n = int.tryParse(_setCtrl.text) ?? 0;
    if (n < 1 || n > 20 || n == _setCount) return;
    setState(() {
      _buildSets(n);
      _setCount = n;
    });
  }

  void _buildSets(int n) {
    while (_sets.length < n) _sets.add(_SetData());
    while (_sets.length > n) _sets.removeLast().dispose();
  }

  // [수정 4] dispose() 구현
  @override
  void dispose() {
    _nameCtrl.dispose();
    _setCtrl.dispose();
    for (final s in _sets) s.dispose();
    super.dispose();
  }

  String _fmtRest(int sec) {
    if (sec == 0) return '없음';
    if (sec < 60) return '$sec초';
    final m = sec ~/ 60;
    final s = sec % 60;
    return s == 0 ? '$m분' : '$m분 ${s}초';
  }

  void _save() {
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(_snack('종목 이름을 입력하세요', isError: true));
      return;
    }
    for (int i = 0; i < _sets.length; i++) {
      if (double.tryParse(_sets[i].weight.text) == null ||
          int.tryParse(_sets[i].reps.text) == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(_snack('${i + 1}세트의 무게/횟수를 확인하세요', isError: true));
        return;
      }
    }
    widget.onSave(_nameCtrl.text.trim(), List.from(_sets), _restSeconds);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    // ── 키보드 높이 & 사용 가능한 최대 다이얼로그 높이 계산 ──
    final mq = MediaQuery.of(context);
    final keyboardHeight = mq.viewInsets.bottom; // 현재 키보드 높이
    final screenHeight = mq.size.height;
    // 키보드가 올라올수록 다이얼로그 상단 여백이 줄어들어 화면을 꽉 채움
    // 최대 높이 = 화면 - 상태바 - 키보드 - 여유 20px
    final maxDialogHeight = screenHeight - mq.padding.top - keyboardHeight - 20;

    return Dialog(
      backgroundColor: T.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      // ── insetPadding: 키보드가 올라오면 bottom 여백 = 키보드 높이 + 8 ──
      insetPadding: EdgeInsets.fromLTRB(
        20,
        40,
        20,
        keyboardHeight > 0 ? keyboardHeight + 8 : 40,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxDialogHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── 스크롤 가능한 본문 (Flexible → 키보드 올라오면 자동 축소) ──
            Flexible(
              child: SingleChildScrollView(
                // 키보드가 활성 텍스트 필드를 가리지 않도록 자동 스크롤
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 헤더
                    const Text(
                      '운동 추가',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: T.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '세트 수와 휴식시간을 설정하세요',
                      style: TextStyle(fontSize: 12, color: T.sub),
                    ),
                    const SizedBox(height: 16),

                    // 종목 이름 자동완성
                    Autocomplete<String>(
                      optionsBuilder: (v) {
                        if (v.text.isEmpty)
                          return const Iterable<String>.empty();
                        return widget.recentNames.where(
                          (name) =>
                              name.toLowerCase().contains(v.text.toLowerCase()),
                        );
                      },
                      onSelected: (s) => _nameCtrl.text = s,
                      fieldViewBuilder: (ctx, ctrl, focus, onEditingComplete) {
                        return TextField(
                          controller: ctrl,
                          focusNode: focus,
                          onEditingComplete: onEditingComplete,
                          onChanged: (val) => _nameCtrl.text = val,
                          style: const TextStyle(fontSize: 14, color: T.ink),
                          decoration: const InputDecoration(
                            labelText: '종목 이름 (과거 기록 자동완성)',
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),

                    // 세트 수
                    _RowControl(
                      label: '세트 수',
                      onMinus: _setCount > 1
                          ? () => setState(() {
                              _setCtrl.text = '${_setCount - 1}';
                            })
                          : null,
                      onPlus: _setCount < 20
                          ? () => setState(() {
                              _setCtrl.text = '${_setCount + 1}';
                            })
                          : null,
                      child: SizedBox(
                        width: 48,
                        child: TextField(
                          controller: _setCtrl,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: T.ink,
                          ),
                          decoration: _compactDeco(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 휴식시간
                    _RowControl(
                      label: '세트 간 휴식',
                      onMinus: _restSeconds > 0
                          ? () => setState(() => _restSeconds -= _restStep)
                          : null,
                      onPlus: _restSeconds < _restMax
                          ? () => setState(() => _restSeconds += _restStep)
                          : null,
                      child: Container(
                        width: 72,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: T.bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: T.border),
                        ),
                        child: Text(
                          _fmtRest(_restSeconds),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: T.ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 컬럼 헤더
                    Row(
                      children: const [
                        SizedBox(width: 32),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '무게 (kg)',
                            style: TextStyle(
                              fontSize: 11,
                              color: T.sub,
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '횟수',
                            style: TextStyle(
                              fontSize: 11,
                              color: T.sub,
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // 세트 행 목록 (고정 높이 제거 → SingleChildScrollView 안에서 자연스럽게 확장)
                    ...List.generate(
                      _sets.length,
                      (i) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 40,
                              decoration: BoxDecoration(
                                color: T.bg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: T.border),
                              ),
                              child: Center(
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: T.sub,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _sets[i].weight,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: T.ink,
                                ),
                                decoration: _setFieldDeco('0'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _sets[i].reps,
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: T.ink,
                                ),
                                decoration: _setFieldDeco('0'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),

            // ── 버튼 (항상 하단 고정, 절대 스크롤되지 않음) ──
            Container(
              decoration: const BoxDecoration(
                color: T.surface,
                border: Border(top: BorderSide(color: T.border)),
              ),
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: T.border),
                        ),
                      ),
                      child: const Text(
                        '취소',
                        style: TextStyle(
                          color: T.sub,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: T.ink,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        '저장',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _compactDeco() => InputDecoration(
    contentPadding: const EdgeInsets.symmetric(vertical: 8),
    filled: true,
    fillColor: T.bg,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: T.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: T.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: T.ink, width: 1.5),
    ),
  );

  InputDecoration _setFieldDeco(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: T.border),
    contentPadding: const EdgeInsets.symmetric(vertical: 10),
    filled: true,
    fillColor: T.bg,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: T.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: T.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: T.ink, width: 1.5),
    ),
  );
}

// ── − / + 컨트롤 행 ──────────────────────────────
class _RowControl extends StatelessWidget {
  final String label;
  final VoidCallback? onMinus, onPlus;
  final Widget child;
  const _RowControl({
    required this.label,
    required this.onMinus,
    required this.onPlus,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          color: T.sub,
          fontWeight: FontWeight.w500,
        ),
      ),
      const Spacer(),
      _StepBtn(icon: Icons.remove, onTap: onMinus),
      const SizedBox(width: 8),
      child,
      const SizedBox(width: 8),
      _StepBtn(icon: Icons.add, onTap: onPlus),
    ],
  );
}

class _StepBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _StepBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: onTap != null ? T.ink : T.border,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: Colors.white, size: 16),
    ),
  );
}

// ── 공용 위젯 & 유틸 ─────────────────────────────
class _Field extends StatelessWidget {
  final TextEditingController ctrl;
  final String label;
  final bool numeric;
  const _Field({required this.ctrl, required this.label, this.numeric = false});

  @override
  Widget build(BuildContext context) => TextField(
    controller: ctrl,
    keyboardType: numeric
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    style: const TextStyle(fontSize: 14, color: T.ink),
    decoration: InputDecoration(labelText: label),
  );
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  const _Chip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withOpacity(0.08),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500),
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: const TextStyle(
      fontSize: 11,
      color: T.sub,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.8,
    ),
  );
}

SnackBar _snack(String msg, {bool isError = false}) => SnackBar(
  content: Text(msg, style: const TextStyle(fontSize: 13)),
  backgroundColor: isError ? T.red : T.ink,
  behavior: SnackBarBehavior.floating,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  margin: const EdgeInsets.all(16),
  duration: const Duration(seconds: 2),
);
