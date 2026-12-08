import { registerRootComponent } from 'expo';
import React from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';

declare const require: any;

/**
 * The app is loaded through require() so that a failure while its modules are still being set up
 * shows a screen with the reason instead of leaving the splash on the phone forever. That exact
 * failure happened once (a storage call made during module evaluation threw, the entry component was
 * never registered, and the splash never lifted), so it gets a screen of its own.
 *
 * No JSX in this file: it is index.ts, not .tsx.
 */
let App: any = null;
let bootError = '';
try {
  App = require('./App').default;
} catch (e: any) {
  bootError = String((e && e.message) || e);
}

function BootFailed() {
  return React.createElement(
    View,
    { style: s.root },
    React.createElement(
      ScrollView,
      { contentContainerStyle: s.scroll },
      React.createElement(Text, { style: s.title }, 'بصيرة مش قادرة تقوم'),
      React.createElement(Text, { style: s.body }, 'حصل خطأ والتطبيق ماقدرش يفتح. جرّب تقفله وتفتحه تاني، ولو فضل كده ابعت الرسالة اللي تحت.'),
      React.createElement(Text, { style: s.err }, bootError || 'خطأ غير معروف'),
    ),
  );
}

const s = StyleSheet.create({
  root: { flex: 1, backgroundColor: '#06201C' },
  scroll: { flexGrow: 1, justifyContent: 'center', padding: 26 },
  title: { color: '#F4F1E6', fontSize: 20, fontWeight: '700', textAlign: 'center', marginBottom: 14 },
  body: { color: '#9FE8D6', fontSize: 14, lineHeight: 24, textAlign: 'center', marginBottom: 18 },
  err: { color: '#FFB4B4', fontSize: 12, lineHeight: 20, textAlign: 'left' },
});

registerRootComponent(bootError ? BootFailed : App);
