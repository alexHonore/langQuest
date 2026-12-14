import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { createRoot } from 'react-dom/client';
import { LessonAudio } from './lesson-audio';
import { Models, ModelGroups } from './models';
import type { ModelPurpose } from '@langquest/contracts';
import {
  AudioLines,
  Cpu,
  Monitor,
  BarChart3,
  ChevronRight,
  LogOut,
  Mail,
  Moon,
  Settings,
  Sun,
  Wallet,
} from 'lucide-react';
import { Spending } from '@/app/(studio)/spending/spending';
import { AnalyticsScreen } from '@/app/(studio)/analytics/analytics-screen';
import { ApiHealth } from '@/app/(studio)/settings/api-health';
import { Lanterns, Melo } from '@/src/components/brand';
import { Button, Card, Field, Input, Notice, PageHeader } from '@/src/components/ui';
import { I18nProvider, useI18n } from '@/src/lib/i18n/client';
import { useApplyScheme, useScheme, useSchemePreference } from '@/src/lib/visual/scheme';
import { themeCss } from '@/src/lib/visual/theme';
import { client, staffMember, type Staff } from './auth';

function Login({ reason, onSignedIn }: { reason: string; onSignedIn: () => Promise<void> }) {
  const { t, locale } = useI18n();
  const fr = locale === 'fr';
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [usePassword, setUsePassword] = useState(false);
  const [busy, setBusy] = useState(false);
  const [sent, setSent] = useState(false);
  const [failed, setFailed] = useState(false);

  async function login(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (busy) return;
    setBusy(true);
    setFailed(false);
    setSent(false);
    try {
      if (usePassword) {
        const { error } = await client.auth.signInWithPassword({ email: email.trim(), password });
        setPassword('');
        if (error) throw error;
        await onSignedIn();
      } else {
        const { error } = await client.auth.signInWithOtp({
          email: email.trim(),
          options: { shouldCreateUser: false, emailRedirectTo: location.origin + '/admin/' },
        });
        // Avoid disclosing the membership of an address to a signed-out visitor.
        if (error && error.status !== 400 && error.status !== 422) throw error;
        setSent(true);
      }
    } catch {
      setFailed(true);
    } finally {
      setBusy(false);
    }
  }
  return (
    <main className="portal-login">
      <section className="portal-card">
        <div className="portal-illustration">
          <Lanterns />
          <Melo size={100} className="relative" />
        </div>
        <h1 className="text-center text-2xl font-bold tracking-tight">LangQuest Studio</h1>
        <p className="mb-6 mt-2 text-center text-fg-muted">
          {fr ? 'Accès réservé aux administrateurs' : 'Administrator sign-in'}
        </p>
        <form className="space-y-4" onSubmit={login}>
          <Field label={t('admin.ui.email')}>
            {(id) => (
              <Input
                id={id}
                autoComplete="username"
                type="email"
                value={email}
                onChange={(e) => {
                  setSent(false);
                  setEmail(e.target.value);
                }}
                required
              />
            )}
          </Field>
          {usePassword && (
            <Field label={t('admin.ui.password')}>
              {(id) => (
                <Input
                  id={id}
                  autoComplete="current-password"
                  type="password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  required
                />
              )}
            </Field>
          )}
          {failed ? (
            <Notice tone="error">
              {usePassword
                ? fr
                  ? 'Vérifiez votre adresse et votre mot de passe.'
                  : 'Check your email and password.'
                : fr
                  ? 'Envoi impossible. Réessayez dans une minute.'
                  : 'Could not send a link. Try again in a minute.'}
            </Notice>
          ) : sent ? (
            <Notice tone="success">
              {fr
                ? 'Si votre compte existe, ouvrez le lien reçu par courriel dans ce navigateur.'
                : 'If your account exists, open the link in your email in this browser.'}
            </Notice>
          ) : reason === 'norole' ? (
            <Notice tone="warning">{t('admin.ui.noRole')}</Notice>
          ) : (
            reason && (
              <Notice tone="error">
                {reason === 'unavailable'
                  ? fr
                    ? 'Vérification impossible. Actualisez la page.'
                    : 'Could not verify your role. Refresh the page.'
                  : fr
                    ? 'Demandez un nouveau lien dans ce navigateur.'
                    : 'Request a new link in this browser.'}
              </Notice>
            )
          )}
          <Button
            className="w-full justify-center"
            loading={busy}
            type="submit"
            variant="primary"
            icon={usePassword ? <ChevronRight size={16} /> : <Mail size={16} />}
          >
            {usePassword
              ? t('admin.ui.signIn')
              : fr
                ? 'Recevoir un lien de connexion'
                : 'Email me a sign-in link'}
          </Button>
          <Button
            className="w-full justify-center"
            variant="ghost"
            disabled={busy}
            onClick={() => {
              setUsePassword(!usePassword);
              setSent(false);
              setPassword('');
              setFailed(false);
            }}
          >
            {usePassword
              ? fr
                ? 'Utiliser un lien par courriel'
                : 'Use an email link'
              : fr
                ? 'Utiliser un mot de passe'
                : 'Use a password'}
          </Button>
        </form>
      </section>
    </main>
  );
}

function Preferences({ user, models }: { user: Staff; models: (purpose: ModelPurpose) => void }) {
  const { locale } = useI18n();
  const fr = locale === 'fr';
  const [events, setEvents] = useState<
    { id: string; action: string; created_at: string; actor_role: string | null }[] | null
  >(null);
  const [error, setError] = useState(false);
  useEffect(() => {
    let cancelled = false;
    void client
      .from('audit_logs')
      .select('id,action,actor_role,created_at')
      .order('created_at', { ascending: false })
      .limit(25)
      .then((r) => {
        if (!cancelled) {
          setEvents(r.data);
          setError(!!r.error);
        }
      });
    return () => {
      cancelled = true;
    };
  }, []);
  return (
    <div className="space-y-5">
      <PageHeader title={fr ? 'Paramètres' : 'Settings'} />
      <div className="grid gap-4 md:grid-cols-2">
        <Card title={fr ? 'Mon compte' : 'My account'}>
          <p className="break-all">{user.email}</p>
          <p className="mt-1 font-semibold text-accent-text">
            {user.role === 'super_admin' ? 'Super admin' : 'Admin'}
          </p>
        </Card>
        <Card title={fr ? 'Service LangQuest' : 'LangQuest API'}>
          <ApiHealth />
          <p className="mt-3 text-fg-muted">
            {fr
              ? 'Les limites et les alertes se règlent dans Dépenses.'
              : 'Manage monthly limits and alerts under Spending.'}
          </p>
        </Card>
      </div>
      <Card title={fr ? 'Modèles IA' : 'AI models'}>
        <ModelGroups onSelect={models} />
      </Card>
      <Card title={fr ? 'Activité administrative récente' : 'Recent admin activity'}>
        {error ? (
          <Notice tone="error">
            {fr ? 'Journal inaccessible.' : 'Unable to load the audit log.'}
          </Notice>
        ) : !events ? (
          '…'
        ) : events.length === 0 ? (
          fr ? (
            'Aucune activité.'
          ) : (
            'No activity yet.'
          )
        ) : (
          events.map((event) => (
            <div
              className="flex flex-wrap items-center justify-between gap-1 border-b border-border py-3"
              key={event.id}
            >
              <span className="font-medium">{event.action}</span>
              <span className="text-xs text-fg-muted">
                {event.actor_role?.replaceAll('_', ' ')} ·{' '}
                {new Date(event.created_at).toLocaleString(locale)}
              </span>
            </div>
          ))
        )}
      </Card>
    </div>
  );
}

function Studio({ changeLocale }: { changeLocale: () => void }) {
  const { locale } = useI18n();
  const fr = locale === 'fr';
  const [user, setUser] = useState<Staff | null>(null);
  const [loading, setLoading] = useState(true);
  const [reason, setReason] = useState('');
  const [purpose, setPurpose] = useState<ModelPurpose>('learner');
  const [tab, setTab] = useState('spending');
  const [device, setDevice] = useState<string | null>(null);
  const scheme = useScheme();
  const [, setScheme] = useSchemePreference();
  useApplyScheme();
  const check = useCallback(async () => {
    try {
      const next = await staffMember();
      setUser(next);
      setReason('');
    } catch (e) {
      setUser(null);
      const message = e instanceof Error ? e.message : 'unavailable';
      setReason(message);
      if (message === 'norole') await client.auth.signOut({ scope: 'local' });
    } finally {
      setLoading(false);
    }
  }, []);
  useEffect(() => {
    const callback = !!(location.search || location.hash);
    const { data } = client.auth.onAuthStateChange((event) => {
      if (event === 'SIGNED_OUT') {
        setUser(null);
        setTab('spending');
      }
    });
    void client.auth
      .getSession()
      .then(async (r) => {
        if (callback) history.replaceState(null, '', '/admin');
        if (r.data.session) await check();
        else {
          if (callback || r.error) setReason('signin');
          setLoading(false);
        }
      })
      .catch(() => {
        setReason('unavailable');
        setLoading(false);
      });
    return () => data.subscription.unsubscribe();
  }, [check]);
  useEffect(() => {
    if (!user) return;
    const timer = setInterval(() => void check(), 60000);
    return () => clearInterval(timer);
  }, [user, check]);
  const tabs = [
    { id: 'spending', title: fr ? 'Dépenses' : 'Spending', Icon: Wallet },
    { id: 'devices', title: fr ? 'Appareils' : 'Devices', Icon: Monitor },
    { id: 'analytics', title: fr ? 'Analyses' : 'Analytics', Icon: BarChart3 },
    { id: 'audio', title: fr ? 'Audio des leçons' : 'Lesson audio', Icon: AudioLines },
    { id: 'models', title: fr ? 'Modèles' : 'AI models', Icon: Cpu },
    { id: 'settings', title: fr ? 'Paramètres' : 'Settings', Icon: Settings },
  ];
  const controls = (
    <div className="flex items-center gap-2">
      <Button variant="ghost" size="sm" onClick={changeLocale}>
        {fr ? 'EN' : 'FR'}
      </Button>
      <Button
        variant="ghost"
        size="sm"
        aria-label={fr ? 'Changer de thème' : 'Change theme'}
        onClick={() => setScheme(scheme === 'light' ? 'dark' : 'light')}
      >
        {scheme === 'light' ? <Moon size={18} /> : <Sun size={18} />}
      </Button>
      {user && (
        <Button
          size="sm"
          onClick={async () => {
            setReason('');
            setUser(null);
            await client.auth.signOut({ scope: 'local' });
          }}
          icon={<LogOut size={15} />}
        >
          {fr ? 'Quitter' : 'Sign out'}
        </Button>
      )}
    </div>
  );
  if (loading)
    return (
      <main className="portal-login" aria-busy>
        LangQuest Studio…
      </main>
    );
  if (!user)
    return (
      <>
        <div className="absolute right-4 top-4 z-10">{controls}</div>
        <Login reason={reason} onSignedIn={check} />
      </>
    );
  return (
    <>
      <header className="border-b border-border bg-surface">
        <div className="portal-width flex flex-wrap items-center justify-between gap-3 py-4">
          <div className="flex items-center gap-2 font-bold">
            <Melo size={38} />
            <span className="text-lg tracking-tight">LangQuest Studio</span>
          </div>
          {controls}
        </div>
        <nav className="portal-width flex gap-3 sm:gap-6">
          {tabs.map(({ id, title, Icon }) => (
            <button
              key={id}
              onClick={() => {
                setDevice(null);
                setTab(id);
              }}
              className="portal-tab"
              aria-current={tab === id ? 'page' : undefined}
            >
              <Icon size={16} />
              {title}
            </button>
          ))}
        </nav>
      </header>
      <main className="portal-width py-6">
        {tab === 'spending' ? (
          <Spending
            key="spending"
            onDevice={(id) => {
              setDevice(id);
              setTab('devices');
              window.scrollTo({ top: 0 });
            }}
          />
        ) : tab === 'devices' ? (
          <Spending key={device ?? 'devices'} deviceView initialDevice={device} />
        ) : tab === 'analytics' ? (
          <>
            <PageHeader title={fr ? 'Analyses' : 'Analytics'} />
            <AnalyticsScreen />
          </>
        ) : tab === 'audio' ? (
          <LessonAudio
            onModels={() => {
              setPurpose('development');
              setTab('models');
            }}
          />
        ) : tab === 'models' ? (
          <Models key={purpose} purpose={purpose} onSelect={setPurpose} />
        ) : (
          <Preferences
            user={user}
            models={(value) => {
              setPurpose(value);
              setTab('models');
              window.scrollTo({ top: 0 });
            }}
          />
        )}
      </main>
    </>
  );
}

function App() {
  const [locale, setLocale] = useState<'en' | 'fr'>(() =>
    localStorage.getItem('studio.locale') === 'fr' ? 'fr' : 'en',
  );
  useEffect(() => {
    document.documentElement.lang = locale;
    localStorage.setItem('studio.locale', locale);
  }, [locale]);
  return (
    <I18nProvider locale={locale}>
      <Studio changeLocale={() => setLocale(locale === 'en' ? 'fr' : 'en')} />
    </I18nProvider>
  );
}
const style = document.createElement('style');
style.textContent = themeCss();
document.head.append(style);
createRoot(document.getElementById('studio')!).render(<App />);
