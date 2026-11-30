import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_pty/flutter_pty.dart';
import '../app.dart';

class TerminalToolbar extends StatefulWidget {
  final Pty? Function() getPty;
  final ValueNotifier<bool> ctrlNotifier;
  final ValueNotifier<bool> altNotifier;

  const TerminalToolbar({
    super.key,
    required this.getPty,
    required this.ctrlNotifier,
    required this.altNotifier,
  });

  @override
  State<TerminalToolbar> createState() => _TerminalToolbarState();
}

class _TerminalToolbarState extends State<TerminalToolbar> {
  bool get _ctrlActive => widget.ctrlNotifier.value;
  bool get _altActive => widget.altNotifier.value;

  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    widget.ctrlNotifier.addListener(_refresh);
    widget.altNotifier.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.ctrlNotifier.removeListener(_refresh);
    widget.altNotifier.removeListener(_refresh);
    _pageController.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _send(String data) {
    final pty = widget.getPty();
    if (pty == null) return;

    if (_ctrlActive) {
      widget.ctrlNotifier.value = false;

      if (data.length == 1) {
        final code = data.toLowerCase().codeUnitAt(0);
        if (code >= 97 && code <= 122) {
          pty.write(Uint8List.fromList([code - 96]));
          return;
        }
      }

      const ctrlMap = {
        '\x1b[A': '\x1b[1;5A',
        '\x1b[B': '\x1b[1;5B',
        '\x1b[C': '\x1b[1;5C',
        '\x1b[D': '\x1b[1;5D',
        '\x1b[H': '\x1b[1;5H',
        '\x1b[F': '\x1b[1;5F',
      };

      pty.write(utf8.encode(ctrlMap[data] ?? data));
      return;
    }

    if (_altActive) {
      widget.altNotifier.value = false;
      pty.write(utf8.encode('\x1b$data'));
      return;
    }

    pty.write(utf8.encode(data));
  }

  Widget _key(
    String label, {
    String? data,
    VoidCallback? onTap,
    bool active = false,
    double width = 40,
  }) {
    const keyColor = AppColors.brandOrange;

    return SizedBox(
      width: width,
      height: 34,
      child: Material(
        color: active
            ? keyColor.withValues(alpha: 0.24)
            : const Color(0xFF1F2530),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap ?? () => _send(data ?? label),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: active ? keyColor : const Color(0xFFE2E8F0),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFamily: 'DejaVuSansMono',
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _keyRow(List<Widget> keys) {
    return Row(
      children: [
        for (final key in keys)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: key,
            ),
          ),
      ],
    );
  }

  Widget _buildPage(List<Widget> firstRow, List<Widget> secondRow) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _keyRow(firstRow),
          const SizedBox(height: 4),
          _keyRow(secondRow),
        ],
      ),
    );
  }

  Widget _pageDot(int index) {
    final selected = _currentPage == index;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: selected ? 12 : 4,
      height: 4,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: selected ? AppColors.brandOrange : Colors.white30,
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final navRow1 = [
      _key('ESC', data: '\x1b', width: double.infinity),
      _key('TAB', data: '\t', width: double.infinity),
      _key('HOME', data: '\x1b[H', width: double.infinity),
      _key('↑', data: '\x1b[A', width: double.infinity),
      _key('END', data: '\x1b[F', width: double.infinity),
      _key('PGUP', data: '\x1b[5~', width: double.infinity),
    ];

    final navRow2 = [
      _key('CTRL', width: double.infinity, active: _ctrlActive, onTap: () {
        widget.ctrlNotifier.value = !_ctrlActive;
        if (!_ctrlActive) widget.altNotifier.value = false;
      }),
      _key('ALT', width: double.infinity, active: _altActive, onTap: () {
        widget.altNotifier.value = !_altActive;
        if (!_altActive) widget.ctrlNotifier.value = false;
      }),
      _key('←', data: '\x1b[D', width: double.infinity),
      _key('↓', data: '\x1b[B', width: double.infinity),
      _key('→', data: '\x1b[C', width: double.infinity),
      _key('PGDN', data: '\x1b[6~', width: double.infinity),
    ];

    final symbolRow1 = [
      for (final symbol in ['/', '-', '|', '~', '_', ':', ';'])
        _key(symbol, data: symbol, width: double.infinity),
    ];

    final symbolRow2 = [
      for (final symbol in ['\\', r'$', '&', '*', '=', '>', '<'])
        _key(symbol, data: symbol, width: double.infinity),
    ];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(4, 4, 4, 2),
      padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
      decoration: BoxDecoration(
        color: const Color(0xCC0B0F14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x66FF7A00)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 72,
              child: Row(
                children: [
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      physics: const PageScrollPhysics(),
                      onPageChanged: (page) {
                        setState(() => _currentPage = page);
                      },
                      children: [
                        _buildPage(navRow1, navRow2),
                        _buildPage(symbolRow1, symbolRow2),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 10,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [_pageDot(0), _pageDot(1)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
