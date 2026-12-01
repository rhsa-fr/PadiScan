import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../services/classifier_service.dart';
import '../services/history_service.dart';
import '../theme/app_theme.dart';
import 'education_screen.dart';
import 'history_screen.dart';
import 'scanner_screen.dart';

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({
    super.key,
    this.cameras,
    required this.classifierService,
  });

  final List<CameraDescription>? cameras;
  final ClassifierService classifierService;

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;

  void _select(int index) {
    if (index == 1) {
      HistoryService.historyNotifier.value++;
    }
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Children dibangun ulang tiap frame agar ScannerScreen menerima
      // isActive terbaru dan dapat menjeda pratinjau di tab lain.
      body: IndexedStack(
        index: _currentIndex,
        children: [
          ScannerScreen(
            cameras: widget.cameras,
            classifierService: widget.classifierService,
            isActive: _currentIndex == 0,
          ),
          HistoryScreen(
            onNavigateToScanner: () => _select(0),
          ),
          const EducationScreen(),
        ],
      ),
      bottomNavigationBar: _PadiBottomBar(
        currentIndex: _currentIndex,
        onSelect: _select,
      ),
    );
  }
}

class _PadiBottomBar extends StatelessWidget {
  const _PadiBottomBar({
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.card,
        border: Border(top: BorderSide(color: AppTheme.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
          child: Row(
            children: [
              Expanded(
                child: _BarItem(
                  icon: Icons.history_rounded,
                  label: 'Riwayat',
                  selected: currentIndex == 1,
                  onTap: () => onSelect(1),
                ),
              ),
              Expanded(
                child: _ScanTab(
                  selected: currentIndex == 0,
                  onTap: () => onSelect(0),
                ),
              ),
              Expanded(
                child: _BarItem(
                  icon: Icons.menu_book_rounded,
                  label: 'Edukasi',
                  selected: currentIndex == 2,
                  onTap: () => onSelect(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.primary : AppTheme.secondary;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 23, color: color),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanTab extends StatelessWidget {
  const _ScanTab({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Pindai daun',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: selected ? AppTheme.primary : AppTheme.primaryContainer,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppTheme.lime : Colors.transparent,
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.center_focus_strong_rounded,
                size: 22,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Pindai',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? AppTheme.primary : AppTheme.secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
