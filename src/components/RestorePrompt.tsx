import React, { useEffect, useState } from 'react';
import { View, Text, TextInput, TouchableOpacity, StyleSheet, Modal, ActivityIndicator } from 'react-native';
import { colors, lazyStyles } from '../theme';
import { Icon } from './Icon';
import { readBackupFile, restartApp } from '../native';
import { setBackupPass, tryAutoRestore } from '../backup';
import { useOverlaySlot } from './overlay';

/**
 * «عندك نسخة احتياطية» — the one question a reinstall is allowed to ask.
 *
 * It shows only when a backup file is actually on the phone, and it never touches anything
 * until the passkey opens the file: a wrong passkey leaves the screen up with «الباسكي غلط».
 * «ابدأ من غير النسخة» is the small, secondary way out, with the warning spelled out.
 */
export function RestorePrompt() {
  const [show, setShow] = useState(false);
  const [pass, setPass] = useState('');
  const [reveal, setReveal] = useState(false);
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);
  const [checked, setChecked] = useState(false);

  useEffect(() => {
    // give the permission gate and the first render a moment, then look for a file
    const t = setTimeout(() => {
      try {
        const txt = readBackupFile('');
        if (txt === '!need' || (txt && txt !== '!bad' && txt.length > 2)) setShow(true);
      } catch {}
      setChecked(true);
    }, 1500);
    return () => clearTimeout(t);
  }, []);

  const slot = useOverlaySlot('restore', checked && show);
  if (!checked || !show || !slot) return null;

  const restore = async () => {
    if (pass.length < 8) { setErr('الباسكي ٨ حروف على الأقل'); return; }
    setBusy(true);
    setErr('');
    setBackupPass(pass);
    const ok = await tryAutoRestore(false);
    setBusy(false);
    if (ok) { setShow(false); restartApp(); return; }
    setErr('الباسكي غلط، أو الملف اتعدّل. مفيش حاجة اتغيّرت.');
  };

  return (
    <Modal visible transparent={false} animationType="fade" onRequestClose={() => {}}>
      <View style={s.root}>
        <View style={s.card}>
          <View style={s.badge}><Icon name="bookmark" size={26} color={colors.gold} /></View>
          <Text style={s.title}>عندك نسخة احتياطية</Text>
          <Text style={s.body}>اكتب الباسكي اللي عملت بيه النسخة، وهنرجّع وردك وسلسلتك وإعداداتك.</Text>

          <View style={s.field}>
            <TextInput
              value={pass}
              onChangeText={(v) => { setPass(v); setErr(''); }}
              placeholder="الباسكي"
              placeholderTextColor={colors.muted}
              secureTextEntry={!reveal}
              autoCorrect={false}
              autoCapitalize="none"
              style={s.input}
              textAlign="right"
            />
            <TouchableOpacity onPress={() => setReveal(!reveal)} hitSlop={10} style={s.eye}>
              <Text style={s.eyeTxt}>{reveal ? 'اخفي' : 'بيّن'}</Text>
            </TouchableOpacity>
          </View>

          {!!err && <Text style={s.err}>{err}</Text>}

          <TouchableOpacity style={[s.primary, busy && { opacity: 0.6 }]} onPress={restore} disabled={busy} activeOpacity={0.85}>
            {busy ? <ActivityIndicator color={colors.bgTop} /> : <Text style={s.primaryTxt}>استرجاع</Text>}
          </TouchableOpacity>

          <TouchableOpacity onPress={() => setShow(false)} activeOpacity={0.7} style={s.skip}>
            <Text style={s.skipTxt}>ابدأ من غير النسخة</Text>
            <Text style={s.skipNote}>البيانات اللي في النسخة مش هترجع لو بدأت من غيرها.</Text>
          </TouchableOpacity>
        </View>
      </View>
    </Modal>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  root: { flex: 1, backgroundColor: colors.bgTop, alignItems: 'center', justifyContent: 'center', padding: 22 },
  card: { width: '100%', maxWidth: 420, backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, borderRadius: 20, padding: 20 },
  badge: { alignSelf: 'center', width: 62, height: 62, borderRadius: 31, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.gold + '18', borderWidth: 1, borderColor: colors.gold + '55', marginBottom: 14 },
  title: { color: colors.text, fontSize: 20, fontWeight: '600', textAlign: 'center', marginBottom: 8 },
  body: { color: colors.muted, fontSize: 13, lineHeight: 21, textAlign: 'center', marginBottom: 18 },
  field: { flexDirection: 'row-reverse', alignItems: 'center', backgroundColor: colors.bgTop, borderWidth: 1, borderColor: colors.glassBorder, borderRadius: 14, paddingHorizontal: 10 },
  input: { flex: 1, color: colors.text, fontSize: 15, paddingVertical: 12 },
  eye: { padding: 8 },
  eyeTxt: { color: colors.gold, fontSize: 12 },
  err: { color: '#E2765E', fontSize: 12.5, textAlign: 'right', marginTop: 8 },
  primary: { marginTop: 14, backgroundColor: colors.gold, paddingVertical: 15, borderRadius: 18, alignItems: 'center' },
  primaryTxt: { color: colors.bgTop, fontSize: 16, fontWeight: '700' },
  skip: { alignItems: 'center', paddingTop: 16 },
  skipTxt: { color: colors.muted, fontSize: 13, textDecorationLine: 'underline' },
  skipNote: { color: colors.muted, fontSize: 11, marginTop: 6, textAlign: 'center' },
}));
