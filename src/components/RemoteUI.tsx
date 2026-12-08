import React, { useEffect, useState } from 'react';
import { View, Text, Modal, TouchableOpacity, ScrollView, StyleSheet, Linking, ActivityIndicator, Alert, BackHandler } from 'react-native';
import { Glass } from './Glass';
import { colors, lazyStyles } from '../theme';
import { Banner, Announcement, DEFAULT_WELCOME, RemoteConfig, cachedConfig, refreshConfig, notifyNew, markSeen, seenIds, welcomeSeenId, setWelcomeSeen, welcomeEverSeen, setWelcomeEverSeen } from '../remote';
import { Icon, hasIcon } from './Icon';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { installedVersionCode } from '../update';
import { useOverlaySlot } from './overlay';

export function useRemote() {
  const [cfg, setCfg] = useState<RemoteConfig>({});
  const [unseen, setUnseen] = useState<Announcement[]>([]);
  useEffect(() => {
    (async () => {
      setCfg(await cachedConfig());
      const fresh = await refreshConfig();
      if (fresh) { setCfg(fresh); await notifyNew(fresh); }
      const c = fresh || (await cachedConfig());
      const seen = await seenIds();
      setUnseen((c.announcements || []).filter((a) => !seen.includes(a.id)));
    })();
  }, []);
  return { cfg, unseen, clearUnseen: async () => { await markSeen((cfg.announcements || []).map((a) => a.id)); setUnseen([]); } };
}

export function BannerBoard({ banners }: { banners: Banner[] }) {
  const list = banners.filter((b) => b.on !== false);
  if (!list.length) return null;
  return (
    <ScrollView horizontal showsHorizontalScrollIndicator={false} style={{ marginBottom: 12, marginHorizontal: -20 }} contentContainerStyle={{ paddingHorizontal: 20, gap: 10, flexDirection: 'row-reverse' }}>
      {list.map((b) => (
        <TouchableOpacity key={b.id} activeOpacity={0.85} disabled={!b.link} onPress={() => { const l = safeUrl(b.link); if (l) Linking.openURL(l).catch(() => {}); }}
          style={[s.banner, { backgroundColor: b.bg || colors.primary }]}>
          {hasIcon(b.icon) ? <Icon name={b.icon} size={28} color={b.fg || '#fff'} /> : <Icon name="star" size={28} color={b.fg || '#fff'} />}
          <View style={{ flex: 1, paddingRight: 10 }}>
            {!!b.title && <Text style={[s.bTitle, { color: b.fg || '#fff' }]}>{b.title}</Text>}
            {!!b.text && <Text style={[s.bText, { color: b.fg || '#fff' }]}>{b.text}</Text>}
            {!!b.link && (
              <View style={{ flexDirection: 'row-reverse', alignItems: 'center', gap: 4, alignSelf: 'flex-end' }}>
                <Text style={[s.bLink, { color: b.fg || '#fff' }]}>{b.linkLabel || 'المزيد'}</Text>
                <Icon name="chevL" size={14} color={b.fg || '#fff'} />
              </View>
            )}
          </View>
        </TouchableOpacity>
      ))}
    </ScrollView>
  );
}

const SKIP_KEY = 'upd-skip';

/** A link typed into the control page may come without https:// or with stray spaces; make it openable. */
const safeUrl = (raw?: string) => {
  const v = (raw || '').trim();
  if (!v) return '';
  return /^https?:\/\//i.test(v) ? v : 'https://' + v.replace(/^\/+/, '');
};

export function WelcomeAndUpdate({ cfg }: { cfg: RemoteConfig }) {
  const welcome = cfg.welcome || DEFAULT_WELCOME;
  const [showWelcome, setShowWelcome] = useState(false);
  const [upd, setUpd] = useState(false);

  useEffect(() => { welcomeEverSeen().then((seen) => { if (!seen) setShowWelcome(true); }); }, []);

  // A light "there is a newer version" notice: it only opens the download link in the browser. It never downloads or
  // installs anything, and it does not come back for a version he has already waved away.
  const u = cfg.update;
  useEffect(() => {
    if (!u || u.enabled === false || !u.versionCode || !u.apkUrl) return;
    if (u.versionCode <= installedVersionCode()) return;
    AsyncStorage.getItem(SKIP_KEY).then((v) => { if (u.force || String(u.versionCode) !== v) setUpd(true); }).catch(() => {});
  }, [u?.versionCode]);
  // the control page can mark a release as mandatory: then the notice comes back every launch and has no "not now"
  const forced = !!u?.force;
  const later = () => { setUpd(false); if (!forced && u?.versionCode) AsyncStorage.setItem(SKIP_KEY, String(u.versionCode)).catch(() => {}); };
  const openLink = () => {
    const url = safeUrl(u?.apkUrl);
    if (url) Linking.openURL(url).catch(() => {});
    later();
  };

  // The welcome card is a plain overlay in the app's own window, not a second dialog: a Modal
  // stacked on another Modal is what left «ابدأ» dead over the permission gate on the phone.
  const welcomeSlot = useOverlaySlot('welcome', showWelcome);
  const updSlot = useOverlaySlot('update', upd && !showWelcome);
  const dismissWelcome = () => { setWelcomeEverSeen(); setWelcomeSeen(welcome.id).catch(() => {}); setShowWelcome(false); };
  useEffect(() => {
    if (!showWelcome) return;
    const sub = BackHandler.addEventListener('hardwareBackPress', () => { dismissWelcome(); return true; });
    return () => { sub.remove(); };
  }, [showWelcome]);

  return (
    <>
      {welcomeSlot && (
        <View style={s.cover}>
          <Glass strong style={[s.dlg, { backgroundColor: colors.bgMid }]}>
            <View style={{ alignItems: 'center' }}><Icon name="mosque" size={46} color={colors.gold} /></View>
            <Text style={s.dTitle}>{welcome.title}</Text>
            <Text style={s.dBody}>{welcome.body}</Text>
            <TouchableOpacity style={s.dBtn} onPress={dismissWelcome}>
              <Text style={s.dBtnTxt}>{welcome.button || 'ابدأ'}</Text>
            </TouchableOpacity>
          </Glass>
        </View>
      )}
      <Modal visible={updSlot} transparent animationType="fade" onRequestClose={forced ? () => {} : later}>
        <View style={s.wrap}>
          <Glass strong style={[s.dlg, { backgroundColor: colors.bgMid }]}>
            <View style={{ alignItems: 'center' }}><Icon name="download" size={42} color={colors.gold} /></View>
            <Text style={s.dTitle}>فيه نسخة جديدة</Text>
            <Text style={s.dBody}>{u?.versionName ? `الإصدار ${u.versionName}\n` : ''}{u?.notes || 'تحسينات وإصلاحات.'}</Text>
            <TouchableOpacity style={s.dBtn} onPress={openLink}><Text style={s.dBtnTxt}>تحميل من المتصفح</Text></TouchableOpacity>
            {!forced && <TouchableOpacity onPress={later}><Text style={[s.dBody, { textAlign: 'center', marginTop: 12 }]}>مش دلوقتي</Text></TouchableOpacity>}
          </Glass>
        </View>
      </Modal>
    </>
  );
}

export function InboxModal({ visible, onClose, items }: { visible: boolean; onClose: () => void; items: Announcement[] }) {
  return (
    <Modal visible={visible} transparent animationType="slide" onRequestClose={onClose}>
      <View style={[s.wrap, { justifyContent: 'flex-end', padding: 0 }]}>
        <View style={[s.sheet, { backgroundColor: colors.bgMid }]}>
          <Text style={s.dTitle}>الإشعارات</Text>
          <ScrollView>
            {items.length === 0 && <Text style={[s.dBody, { textAlign: 'center', marginVertical: 20 }]}>لا توجد إشعارات حالياً</Text>}
            {items.map((a) => (
              <View key={a.id} style={s.item}>
                <Text style={s.iTitle}>{a.title}</Text>
                <Text style={s.dBody}>{a.body}</Text>
                {!!a.date && <Text style={s.iDate}>{a.date}</Text>}
              </View>
            ))}
          </ScrollView>
          <TouchableOpacity style={s.dBtn} onPress={onClose}><Text style={s.dBtnTxt}>إغلاق</Text></TouchableOpacity>
        </View>
      </View>
    </Modal>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  banner: { width: 290, minHeight: 92, borderRadius: 22, padding: 14, flexDirection: 'row-reverse', alignItems: 'center' },
  bTitle: { fontSize: 17, fontWeight: '700', textAlign: 'right' },
  bText: { fontSize: 13, textAlign: 'right', marginTop: 2, opacity: 0.92 },
  bLink: { fontSize: 12, textAlign: 'right', marginTop: 6, fontWeight: '700' },
  wrap: { flex: 1, backgroundColor: 'rgba(0,0,0,0.65)', justifyContent: 'center', padding: 24 },
  cover: { position: 'absolute', left: 0, right: 0, top: 0, bottom: 0, backgroundColor: 'rgba(0,0,0,0.65)', justifyContent: 'center', padding: 24, zIndex: 40, elevation: 40 },
  dlg: { padding: 22 },
  dTitle: { color: colors.text, fontSize: 22, fontWeight: '700', textAlign: 'center', marginVertical: 8 },
  dBody: { color: colors.muted, fontSize: 15, lineHeight: 26, textAlign: 'right' },
  dBtn: { marginTop: 18, backgroundColor: colors.primary, borderRadius: 18, paddingVertical: 12, alignItems: 'center' },
  dBtnTxt: { color: '#fff', fontSize: 17, fontWeight: '700' },
  bar: { height: 8, borderRadius: 4, backgroundColor: 'rgba(128,128,128,0.3)', overflow: 'hidden' },
  barFill: { height: 8, backgroundColor: colors.primary, alignSelf: 'flex-end' },
  sheet: { maxHeight: '75%', borderTopLeftRadius: 26, borderTopRightRadius: 26, padding: 20 },
  item: { borderTopWidth: 1, borderTopColor: 'rgba(128,128,128,0.25)', paddingVertical: 12 },
  iTitle: { color: colors.text, fontSize: 17, fontWeight: '600', textAlign: 'right', marginBottom: 4 },
  iDate: { color: colors.muted, fontSize: 12, textAlign: 'right', marginTop: 4 },
}));
