// What the menu shows, derived from `cordelia status --json` as the Mac menu's
// Model.swift derives it. Nothing here touches GNOME Shell, so it runs headless
// in the tests.

/// The commit of the Mac menu that this one matches. See the README, "Keeping in step".
export const TRACKS = '5225808';

// ── Settings ─────────────────────────────────────────────────────────────

/// The settings, from the text of the settings file, or the defaults where
/// there is no file (`text` is null). A file that can't be read counts as a
/// never-sync list that matches everything, so a broken file never lets
/// anything widen.
export function parseConfig(text, home) {
    const command = `${home}/.cordelia/bin/cordelia`;
    if (text === null)
        return {command, never: [], broken: false};
    const closed = {command, never: ['*'], broken: true};
    let cfg;
    try {
        cfg = JSON.parse(text);
    } catch {
        return closed;
    }
    if (!record(cfg))
        return closed;
    let never = [];
    if (cfg.never !== undefined && cfg.never !== null) {
        if (!Array.isArray(cfg.never))
            return closed;
        never = cfg.never.map(n => String(n).trim()).filter(n => n);
    }
    return {command: expandTilde(string(cfg.command) || command, home), never, broken: false};
}

// ── The node's answer ────────────────────────────────────────────────────

function string(value) {
    return typeof value === 'string' ? value : '';
}

function strings(value) {
    return Array.isArray(value) ? value.filter(v => typeof v === 'string') : [];
}

/// `value` where it is a record of the node's answer, and null otherwise.
function record(value) {
    return value !== null && typeof value === 'object' && !Array.isArray(value) ? value : null;
}

function records(value) {
    return Array.isArray(value) ? value.filter(v => record(v)) : [];
}

/// A number of the node's answer, and null for anything else.
export function integer(value) {
    return typeof value === 'number' ? Math.trunc(value) : null;
}

export function model(status, home) {
    const st = record(status) ?? {};
    const s = record(st.sync) ?? {};
    const available = strings(s.available);
    const m = {};

    m.state = string(st.state) || 'uninitialised';
    m.summary = string(st.summary);
    // The node's: "red", "amber", or "" where none holds. The menu draws it,
    // and works nothing out itself.
    m.level = ['red', 'amber'].includes(st.level) ? st.level : '';
    // Everything that holds, red first, each with its level and what it says.
    m.holds = records(st.holds).map(h => ({level: string(h.level), says: plain(h.says)}));
    // What only other people can end. A note has no level.
    m.notes = records(st.notes).map(n => plain(n.says));
    m.installed = Object.keys(st).length > 0 && st.state !== 'uninitialised';
    m.running = st.running === true;
    m.role = string(st.role);
    // The command's version and the running node's. A node goes on running the
    // version it was started as until it is restarted.
    m.version = string(st.version);
    m.nodeVersion = string(st.node_version);
    m.otherVersion = m.running && m.state !== 'busy' && m.version !== '' && m.nodeVersion !== m.version;

    m.syncOn = s.enabled === true;
    m.mappings = records(s.mappings).map(r => ({folder: string(r.folder), name: string(r.name)}));
    // Home memory syncs where the home directory is mapped: as "~", or under a
    // name of its own.
    const homeMapping = m.mappings.find(r => r.name === '~' || (home && r.folder === home));
    m.home = homeMapping !== undefined;
    m.homeName = homeMapping?.name ?? '';
    m.syncing = records(s.projects).map(p => ({
        name: string(p.project),
        cwd: string(p.cwd),
        error: string(p.error),
        waiting: p.waiting === true,
        tooLarge: strings(p.too_large),
        failed: (Array.isArray(p.failed) ? p.failed.length : 0) + (integer(p.failed_more) ?? 0),
    }));
    m.homeEntry = m.home ? m.syncing.find(p => p.name === m.homeName) ?? null : null;
    m.projects = m.syncing.filter(p => !m.home || p.name !== m.homeName);
    // Nothing is sent from this device, and what is in its folders stays on it.
    const stands = string(s.stands);
    m.staysHere = string(s.publishes_nothing) !== '' || (stands !== '' && stands !== 'applied');
    m.conflicts = strings(s.conflicts);
    m.homeAvailable = available.includes('~');
    m.found = records(s.unmapped).filter(e => e.home !== true).map(e => folderRow(e, false, available, home));
    m.elsewhere = available.filter(n => n !== '~' && !m.found.some(f => f.under === n));

    const notice = record(s.notice);
    m.noticed = notice !== null;
    m.stoppedSyncing = records(notice?.folders).filter(e => e.mapped !== true)
        .map(e => folderRow(e, true, available, home));
    m.noticeNotKnown = notice?.not_known === true;
    m.noticeDay = string(records(notice?.records)[0]?.at).slice(0, 10);

    const person = record(st.person);
    m.hasPerson = person !== null;
    m.noPhrase = person?.state === 'no_phrase';
    m.personShort = plain(person?.short);
    m.cannotGoOn = m.hasPerson && !m.noPhrase ? whole(person.cannot_go_on) : '';
    m.devices = records(person?.devices).map(d => personDevice(d, false));
    m.added = records(person?.added).map(d => personDevice(d, true));
    m.notices = records(person?.notices).map(n => plain(n.says)).filter(n => n);
    m.mayAdd = person?.may_add === true;
    m.relays = relayRows(st, m.hasPerson && !m.noPhrase ? records(person.relays) : []);
    m.noRelay = !m.relays.some(r => r.connected);
    m.deviceKey = string(st.device);
    m.waiting = integer(st.outbox_waiting) ?? 0;

    // The messages that wait for the person. A shared channel's count is in its
    // own entry. Only a number above 0 adds.
    const shared = record(st.shared);
    const channels = records(shared?.channels);
    m.unreadForYou = [record(st.messages), ...channels].map(c => integer(c?.unread_by_a_person))
        .filter(n => n > 0).reduce((a, b) => a + b, 0);

    m.lastChangeAt = string(s.last_change_at);
    const repositories = records(shared?.repositories);
    m.teams = repositories.map(r => ({
        name: plain(r.name) || plain(r.identity),
        // `isIn` is null where the node cannot say.
        members: records(r.members).map(d => ({
            label: plain(d.label),
            key: string(d.key),
            isIn: typeof d.in === 'boolean' ? d.in : null,
        })),
        lines: records(r.lines).map(l => ({says: plain(l.says), amber: l.amber === true})).filter(l => l.says),
        fetched: string(record(r.read)?.fetched),
    }));
    const named = repositories.map(r => r.name);
    m.otherChannels = strings(channels.map(c => c.name)).filter(n => !named.includes(n)).map(plain).filter(n => n);
    return m;
}

function personDevice(d, added) {
    const from = added ? plain(record(d.by)?.label) : '';
    return {
        key: string(d.key),
        label: plain(d.label),
        words: plain(d.words),
        thisDevice: d.this_device === true,
        left: d.left === true,
        note: from ? `added from ${from}` : '',
        counted: d.counted !== false,
        whyNot: plain(d.why_not),
    };
}

/// One folder the node lists as found and not syncing, or names in its notice.
///
/// `args` is what the menu maps it with. It is there only where the node says
/// that `cordelia sync map` would sync that folder. `command` is there where
/// the folder can be mapped only under a name that a person gives it: it is
/// copied, for a terminal. A row with neither says why the node would not map
/// it. `under` is the name it would sync under.
function folderRow(e, noticed, available, home) {
    const cwd = string(e.cwd);
    const name = plain(e.name);
    let says = plain(e.says);
    const out = {title: '', detail: '', under: name, args: null, command: '', cwd: ''};
    // What the notice names had a name, and what was found would get one.
    const was = !noticed ? '' : name ? `Synced as ${label(name)}` : 'Synced under no name that was kept';
    if (e.mappable !== true || !cwd) {
        const place = e.why_not === 'laid_out_by_hand' ? `${string(e.folder)}/memory`
            : string(e.directory) || cwd || string(e.folder);
        out.title = plain(shortPath(place, home));
        says ||= 'the node does not say whether it can be mapped';
        out.detail = sentence(joined([was, says], ' · '));
        return out;
    }
    out.cwd = cwd;
    out.title = plain(shortPath(cwd, home));
    if (e.home === true) {
        out.args = ['sync', 'map', cwd, ...name && name !== '~' ? [name] : [], '--home'];
        out.detail = was || 'Home memory';
    } else if (e.needs_name === true) {
        // A folder that was found is offered under its own name. One that the
        // notice names synced under another, so its name is left to a person.
        const own = noticed ? '' : suggestedName(cwd);
        if (own) {
            out.under = own;
            out.args = ['sync', 'map', cwd, own];
            out.detail = `Syncs as ${own}${available.includes(own) ? ' · your other devices sync it' : says ? ` · ${says}` : ''}`;
        } else {
            // A folder whose name holds a control character goes into no command.
            const safe = copyable(cwd);
            if (safe)
                out.command = `cordelia sync map ${shellArg(cwd, home)} <name>`;
            out.detail = sentence(joined([was, says || 'needs a name',
                safe ? '' : "its folder's name cannot be copied safely"], ' · '));
        }
    } else {
        // What was found is named by its remote as it is now. What the notice
        // names is mapped under the name it synced under.
        out.args = ['sync', 'map', cwd, ...noticed && name ? [name] : []];
        out.detail = noticed ? was : name + (available.includes(name) ? ' · your other devices sync it' : '');
    }
    return out;
}

/// The relays this device is set up with, connected or not, each with where
/// this device stands at it once it follows a phrase. A relay the node names
/// only there is listed after them.
function relayRows(st, stands) {
    const peers = record(st.peers) ?? {};
    const connected = records(peers.list);
    const out = [];
    const listed = new Set();
    for (const c of records(peers.relays)) {
        const host = string(c.host);
        const key = string(c.key);
        const peer = key ? connected.findLast(p => p.key === key) : undefined;
        const at = stands.findLast(r => r.relay === host) ?? null;
        const secs = integer(peer?.connected_secs) ?? integer(at?.connected_secs);
        out.push(relayRow(host, string(c.state), secs, plain(c.error), at));
        listed.add(host);
    }
    for (const r of stands) {
        if (!listed.has(string(r.relay)))
            out.push(relayRow(string(r.relay), '', integer(r.connected_secs), '', r));
    }
    return out;
}

function relayRow(name, state, secs, error, at) {
    return {
        name, state, secs, error,
        connected: state === 'connected' || (state === '' && secs !== null),
        // "" where the node does not say, and "unknown" where the relay has not answered.
        latest: !at ? '' : at.holds_latest === true ? 'yes' : at.holds_latest === false ? 'no' : 'unknown',
        noRoom: plain(at?.no_room),
    };
}

// ── The never-sync list ──────────────────────────────────────────────────

function matches(pattern, value) {
    return pattern.endsWith('*') ? value.startsWith(pattern.slice(0, -1)) : value === pattern;
}

/// Whether a sync name or folder is on the never-sync list. `~` is home
/// memory; an entry starting with / or ~/ is a folder; anything else is a
/// name, with a trailing * matching a prefix.
export function onNever(never, {name = '', cwd = '', home}) {
    return never.some(pattern => {
        if (pattern === '~')
            return name === '~';
        if (pattern.startsWith('/') || pattern.startsWith('~/'))
            return cwd !== '' && matches(expandTilde(pattern, home), cwd);
        return name !== '' && matches(pattern.toLowerCase(), name.toLowerCase());
    });
}

/// Anything that syncs although the never-sync list rules it out.
export function violations(m, never, home) {
    const out = [];
    for (const p of m.syncing) {
        const isHome = m.home && p.name === m.homeName;
        if (onNever(never, {name: isHome ? '~' : p.name, cwd: p.cwd, home}) ||
            (isHome && onNever(never, {name: p.name, cwd: p.cwd, home})))
            out.push(isHome || p.name === '~' ? 'Home Memory' : p.name);
    }
    return out;
}

// ── Times and counts ─────────────────────────────────────────────────────

/// How long before `now` a time the node gave was, as a person says it:
/// "just now", "4 days ago". "" where the time cannot be read.
export function ago(stamp, now) {
    const then = Date.parse(stamp.replace(/\.\d+/, ''));
    if (Number.isNaN(then))
        return '';
    const secs = Math.trunc((now - then) / 1000);
    for (const [size, word] of [[86400, 'day'], [3600, 'hour'], [60, 'minute']]) {
        if (secs >= Math.max(size, 90))
            return `${plural(Math.trunc(secs / size), word)} ago`;
    }
    return 'just now';
}

export function duration(secs) {
    const s = Math.max(0, secs);
    if (s < 60)
        return `${s}s`;
    if (s < 3600)
        return `${Math.trunc(s / 60)}m`;
    if (s < 86400)
        return `${Math.trunc(s / 3600)}h ${Math.trunc(s % 3600 / 60)}m`;
    return `${Math.trunc(s / 86400)}d`;
}

/// `1 device`, `3 devices`.
export function plural(n, word) {
    return n === 1 ? `1 ${word}` : `${n} ${word}s`;
}

// ── Text, as the Mac menu writes it ──────────────────────────────────────

export function expandTilde(path, home) {
    if (path === '~')
        return home;
    return path.startsWith('~/') ? home + path.slice(1) : path;
}

/// The name a folder that is not a git project is offered under: its own
/// name, in the characters a sync name allows. "" if nothing usable is left.
function suggestedName(cwd) {
    const name = fileName(cwd).toLowerCase().replace(/[^a-z0-9._-]+/g, '-').replace(/^-+|-+$/g, '');
    return /[a-z0-9]/.test(name) ? name : '';
}

export function shortPath(path, home) {
    return home && (path === home || path.startsWith(`${home}/`)) ? `~${path.slice(home.length)}` : path;
}

export function shortKey(key) {
    const k = plain(key);
    return k.length > 26 ? `${k.slice(0, 18)}…${k.slice(-6)}` : k;
}

export function fileName(path) {
    return path.split('/').filter(p => p).at(-1) ?? path;
}

/// A sync name as people read it.
export function label(name) {
    return name === '~' ? 'home memory' : name;
}

/// Text from the node, or from another device by way of it, as one line that
/// is safe to show. What would break the line becomes a space. What is not
/// seen and turns the direction of the text around, or sits in it with no
/// width, is taken out: a label cannot reorder what is shown beside it.
export function plain(value) {
    if (typeof value !== 'string' && typeof value !== 'number')
        return '';
    return String(value)
        .replace(/[\u061c\u200b-\u200f\u202a-\u202e\u2066-\u2069\ufeff]/g, '')
        // eslint-disable-next-line no-control-regex
        .replace(/[\u0000-\u001f\u007f-\u009f\u2028\u2029]+/g, ' ')
        .trim();
}

/// Whether `text` may go into a command to copy: it holds no control
/// character. A shell argument is quoted, and a line break pasted into a
/// terminal is still a line break.
export function copyable(text) {
    // eslint-disable-next-line no-control-regex
    return !/[\u0000-\u001f\u007f]/.test(text);
}

/// The same, with a capital to begin with.
export function sentence(value) {
    const [first = '', ...rest] = plain(value);
    return first.toUpperCase() + rest.join('');
}

/// The same, as a whole sentence.
export function whole(value) {
    const text = sentence(value);
    return !text || /[.!?]$/.test(text) ? text : `${text}.`;
}

/// The parts that say anything, joined.
export function joined(parts, separator) {
    return parts.filter(p => p).join(separator);
}

/// `text` as one line that is safe to show, cut at `most` characters.
export function cut(text, most) {
    const value = [...plain(text).split(/\s+/).filter(w => w).join(' ')];
    return value.length > most ? `${value.slice(0, most - 1).join('')}…` : value.join('');
}

/// A device's key, as the node writes one.
export function isKey(key) {
    return /^cordelia_pk1[a-z0-9]+$/.test(key) && !key.endsWith('\n');
}

function quoted(text) {
    return `'${text.replaceAll("'", "'\\''")}'`;
}

/// A word as a shell argument, as the node writes one into a command to copy:
/// as it is where that is safe, and quoted otherwise. A name from another
/// device goes into a command, and nothing in it may be read by the shell.
export function shellWord(word) {
    return /^[A-Za-z0-9/._+@][A-Za-z0-9/._+@-]*$/.test(word) ? word : quoted(word);
}

/// A path as a shell argument: with the home directory as ~, outside the
/// quotes where it is quoted, so that the shell still expands it.
function shellArg(path, home) {
    const p = shortPath(path, home);
    const safe = text => /^[A-Za-z0-9/._+-]+$/.test(text);
    if (p === '~')
        return p;
    if (p.startsWith('~/'))
        return safe(p.slice(2)) ? p : `~/${quoted(p.slice(2))}`;
    return safe(p) ? p : quoted(p);
}
