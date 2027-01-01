// Everything the menu changes goes through the cordelia command line, as the
// Mac menu's Actions.swift does it. Anything that widens what syncs asks
// first. What Cordelia does only at a terminal (the recovery phrase, adding,
// accepting and removing a device, clearing a notice) is never run from here:
// its command is copied. Nothing here blocks the shell: every command runs
// beside it, and is stopped when the extension is switched off.

import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import St from 'gi://St';

import * as Dialog from 'resource:///org/gnome/shell/ui/dialog.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as MessageTray from 'resource:///org/gnome/shell/ui/messageTray.js';
import * as ModalDialog from 'resource:///org/gnome/shell/ui/modalDialog.js';

import {addDeviceCommand, command} from './menuTree.js';
import {cut, integer, label, onNever, parseConfig} from './model.js';

const TAGLINE = "Keeps your AI agent's memory the same on all your computers.";

/// The terminals to try, in order, each with what comes before the command.
const TERMINALS = [
    ['xdg-terminal-exec'],
    ['gnome-terminal', '--'],
    ['ptyxis', '--'],
    ['kgx', '--'],
    ['x-terminal-emulator', '-e'],
];

export class Actions {
    /// `changed` is called when something may have changed.
    constructor({version, changed}) {
        this._version = version;
        this._changed = changed;
        this._home = GLib.get_home_dir();
        this._stop = new Gio.Cancellable();
        this._timeouts = new Set();
        this._dialog = null;
        this._notification = null;
    }

    destroy() {
        this._stop.cancel();
        this._timeouts.forEach(id => GLib.source_remove(id));
        this._timeouts.clear();
        this._dialog?.close();
        this._dialog = null;
        this._notification?.destroy();
    }

    get stopped() {
        return this._stop.is_cancelled();
    }

    // ── The node ─────────────────────────────────────────────────────────

    /// The settings, read again each time, so an edit takes effect at once.
    config() {
        const file = Gio.File.new_build_filenamev([this._home, '.config', 'cordelia', 'menubar.json']);
        return new Promise(resolve => {
            file.load_contents_async(this._stop, (_, result) => {
                let text = '';
                try {
                    text = new TextDecoder().decode(file.load_contents_finish(result)[1]);
                } catch (e) {
                    // No file is the defaults. One that is there and cannot be read is a broken one.
                    if (e.matches?.(Gio.IOErrorEnum, Gio.IOErrorEnum.NOT_FOUND))
                        text = null;
                }
                resolve(parseConfig(text, this._home));
            });
        });
    }

    /// Runs a program and gives its exit code and what it printed.
    _run(argv, seconds = 60) {
        return new Promise(resolve => {
            let proc;
            try {
                proc = Gio.Subprocess.new(argv, Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_PIPE);
            } catch (e) {
                resolve({code: 1, out: '', err: e.message});
                return;
            }
            const timeout = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, seconds, () => {
                this._timeouts.delete(timeout);
                proc.force_exit();
                return GLib.SOURCE_REMOVE;
            });
            this._timeouts.add(timeout);
            proc.communicate_utf8_async(null, this._stop, (_, result) => {
                if (this._timeouts.delete(timeout))
                    GLib.source_remove(timeout);
                try {
                    const [, out, err] = proc.communicate_utf8_finish(result);
                    resolve({code: proc.get_if_exited() ? proc.get_exit_status() : 1, out: out ?? '', err: err ?? ''});
                } catch (e) {
                    resolve({code: 1, out: '', err: e.message});
                }
            });
        });
    }

    async _json(cordelia, args, seconds) {
        const r = await this._run([cordelia, ...args, '--json'], seconds);
        try {
            return r.code === 0 ? JSON.parse(r.out) : {};
        } catch {
            return {};
        }
    }

    /// The node's answer to `status --json`, or {} if there is none.
    status(cordelia) {
        return this._json(cordelia, ['status'], 8);
    }

    /// How much memory this device stores, or null where the node does not
    /// say. The caller asks only where `maySize` allows.
    async storedBytes(cordelia) {
        return integer((await this._json(cordelia, ['stats'], 5))?.content_bytes_stored);
    }

    // ── What each row does ───────────────────────────────────────────────

    async perform(act) {
        const config = await this.config();
        if (this.stopped)
            return;
        const cordelia = config.command;
        const home = this._home;
        const listed = (name, cwd) => onNever(config.never, {name, cwd, home});

        switch (act.type) {
        case 'sync':
            await this._change(cordelia, act, act.on ? 'none' : 'last');
            break;

        case 'home':
            if (act.on && listed('~')) {
                this._say('Home memory is on your never-sync list');
            } else if (!act.on || await this._confirm('Sync home memory on this device?',
                'It goes to every device that syncs home memory.', 'Sync Home Memory')) {
                await this._change(cordelia, act, 'last');
            }
            break;

        case 'map':
            if (listed(act.under, act.cwd)) {
                this._say(`${act.title} is on your never-sync list`);
            } else if (await this._confirm('Start syncing this folder?',
                `${act.title}${act.under ? ` as ${label(act.under)}` : ''}\nClaude's memory for it will go to all your devices.`,
                'Start Syncing')) {
                await this._change(cordelia, act, 'first');
            }
            break;

        // All that the command says of it is shown: it may say that this
        // device still holds the name.
        case 'stop':
            if (await this._confirm('Stop syncing this folder here?',
                `${act.title}\nIts files stay where they are.`, 'Stop Syncing'))
                await this._change(cordelia, act, 'said');
            break;

        case 'notice-seen':
            await this._change(cordelia, act, 'none');
            break;

        case 'copy-key': {
            const key = (await this.status(cordelia)).device;
            if (typeof key === 'string' && key)
                this._copy(key, "This device's key is on the clipboard");
            break;
        }

        case 'copy':
            this._copy(act.text, act.note);
            break;

        // Adding a device is done at a terminal, where it asks a yes. This
        // puts the command on the clipboard, with the other device's key in it
        // where the clipboard held one. It runs nothing of Cordelia.
        case 'copy-add-device':
            St.Clipboard.get_default().get_text(St.ClipboardType.CLIPBOARD, (_, text) => {
                if (this.stopped)
                    return;
                const made = addDeviceCommand(text ?? '', act.own);
                this._copy(made.command, made.note);
            });
            break;

        // In the text editor, whatever opens Markdown here.
        case 'open':
            this._launch(() => Gio.AppInfo.get_default_for_type('text/plain', false)
                .launch([Gio.File.new_for_path(act.path)], this._context()), 'Could not open the file');
            break;

        case 'open-url':
            this._launch(() => Gio.AppInfo.launch_default_for_uri(act.url, this._context()), 'Could not open the page');
            break;

        case 'read-messages':
            this._terminal([cordelia, 'msg', 'log']);
            break;

        case 'status-in-terminal':
            this._terminal([cordelia, 'status']);
            break;

        case 'show-log':
            this._terminal(['journalctl', '--user', '--unit', 'cordelia', '--lines', '200', '--follow']);
            break;

        case 'start-node': {
            this._say('Starting the node…');
            const r = await this._run(['systemctl', '--user', 'start', 'cordelia']);
            if (r.code !== 0)
                this._say(lines(r.err)[0] ?? 'The node did not start');
            this._later(2, this._changed);
            break;
        }

        case 'refresh':
            this._changed();
            break;

        case 'about':
            await this._about(cordelia);
            break;
        }
    }

    /// Runs the command of a row, and reports it: the error, or the part of
    /// its output that was asked for. A command that was refused says why, and
    /// nothing is shown as done.
    async _change(cordelia, act, show) {
        const r = await this._run([cordelia, ...command(act)]);
        if (this.stopped)
            return;
        const out = lines(r.out);
        if (r.code !== 0)
            this._say(lines(r.err)[0] ?? out[0] ?? 'The command failed');
        else if (show === 'first')
            this._say(out[0]);
        else if (show === 'last')
            this._say(out.at(-1));
        else if (show === 'said')
            this._say(r.out.trim().split(/\n\s*\n/)[0], 300);
        this._changed();
    }

    // ── Telling the person ───────────────────────────────────────────────

    _say(text, most = 160) {
        const body = cut(text ?? '', most);
        if (!body || this.stopped)
            return;
        // The last thing said takes the place of the one before it, which would
        // otherwise be shown first for its full time.
        this._notification?.destroy();
        const source = new MessageTray.Source({title: 'Cordelia', iconName: 'emblem-synchronizing-symbolic'});
        Main.messageTray.add(source);
        const notification = new MessageTray.Notification({source, title: 'Cordelia', body, isTransient: true});
        notification.connect('destroy', () => {
            if (this._notification === notification)
                this._notification = null;
        });
        this._notification = notification;
        source.addNotification(notification);
    }

    _copy(text, says) {
        if (this.stopped)
            return;
        St.Clipboard.get_default().set_text(St.ClipboardType.CLIPBOARD, text);
        this._say(says);
    }

    _later(seconds, then) {
        if (this.stopped)
            return;
        const id = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, seconds, () => {
            this._timeouts.delete(id);
            then();
            return GLib.SOURCE_REMOVE;
        });
        this._timeouts.add(id);
    }

    /// Asks before doing. Cancel has the focus, so Return never widens anything.
    /// The shell cuts a long title and wraps the text beneath it, so a folder
    /// is named beneath: a person sees the whole of what they agree to.
    _confirm(title, description, ok) {
        return new Promise(resolve => {
            this._show(title, description, answer => [
                {label: 'Cancel', key: Clutter.KEY_Escape, default: true, action: () => answer(false)},
                {label: ok, action: () => answer(true)},
            ], resolve);
        });
    }

    async _about(cordelia) {
        const r = await this._run([cordelia, '--version'], 5);
        if (this.stopped)
            return;
        const node = r.code === 0 ? r.out.trim().split(/\s+/).at(-1) : '';
        this._show('Cordelia', [
            node ? `Version ${node} · Menu ${this._version}` : `Menu ${this._version} · cordelia not found`,
            TAGLINE, 'seeddrill.ai',
        ].join('\n'), answer => [
            {label: 'Close', key: Clutter.KEY_Escape, default: true, action: () => answer(false)},
        ], () => {});
    }

    /// A dialog of the shell's own. Closed in any other way, it answers no.
    _show(title, description, buttons, answered) {
        this._dialog?.close();
        const dialog = new ModalDialog.ModalDialog({destroyOnClose: true});
        dialog.contentLayout.add_child(new Dialog.MessageDialogContent({title, description}));
        let given = false;
        dialog.setButtons(buttons(value => {
            given = value;
            dialog.close();
        }));
        dialog.connect('closed', () => {
            if (this._dialog === dialog)
                this._dialog = null;
            answered(given && !this.stopped);
        });
        this._dialog = dialog;
        dialog.open();
    }

    // ── Other programs ───────────────────────────────────────────────────

    _context() {
        return global.create_app_launch_context(0, -1);
    }

    _launch(launch, failed) {
        try {
            launch();
        } catch (e) {
            console.warn(`Cordelia: ${failed}: ${e.message}`);
            this._say(failed);
        }
    }

    /// Opens a terminal that runs one command and then waits for Enter. The
    /// command is given as arguments, so no shell reads anything in it.
    /// Ctrl+C stops a command that follows a log, and not the wait.
    _terminal(argv) {
        const terminal = TERMINALS.find(([program]) => GLib.find_program_in_path(program));
        if (!terminal) {
            this._say('No terminal was found');
            return;
        }
        const script = 'trap : INT; "$@"; echo; read -r -p "Press Enter to close. " _';
        const line = [...terminal, 'bash', '-c', script, 'cordelia', ...argv]
            .map(a => GLib.shell_quote(a)).join(' ').replaceAll('%', '%%');
        this._launch(() => Gio.AppInfo.create_from_commandline(line, 'Cordelia',
            Gio.AppInfoCreateFlags.SUPPORTS_STARTUP_NOTIFICATION).launch([], this._context()),
        'Could not open a terminal');
    }
}

function lines(text) {
    return text.trim().split('\n').filter(l => l.trim());
}
