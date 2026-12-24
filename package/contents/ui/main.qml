import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC
import org.kde.kirigami as K
import "backend" as Native
import "Model.js" as Model

PlasmoidItem {
    id: root
    readonly property var cfg: Plasmoid.configuration
    readonly property bool demo: cfg.demo
    property bool useWallet: false
    property string temporaryId: ""
    property string temporaryExpiry: ""
    readonly property bool connected: !!cfg.sessionId || !!temporaryId
    readonly property string expiry: temporaryId ? temporaryExpiry : cfg.expiry
    readonly property bool memoryOnly: !!temporaryId || (!cfg.sessionId && !useWallet)
    readonly property var samples: Model.demo()
    property var catalog: []
    property var runs: []
    property var issues: []
    property string op: ""
    property string notice: ""
    property string updated: ""
    property string session: ""
    property bool denied: false
    property bool pinned: false
    property var details: ({})
    property var current: null
    property var project: null
    property int tab: 0
    property string filter: ""
    property bool settings: false
    property bool preferences: false
    readonly property var selected: demo ? samples.projects : JSON.parse(cfg.watchlist || '[]')
    readonly property int count: runs.filter(r => r.state === 'Failed' || r.state === 'Approval').length
    readonly property bool activeJobs: runs.some(r => Model.match(r, 'Running'))
    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal || Plasmoid.formFactor === PlasmaCore.Types.Vertical
    preferredRepresentation: inPanel ? compactRepresentation : fullRepresentation
    hideOnWindowDeactivate: !pinned
    toolTipMainText: 'Terrakube Watch'
    toolTipSubText: demo ? 'Offline preview' : count + ' failures or pending approvals'

    function navigate() {
        current = null;
        project = null;
        filter = '';
        details = {};
    }
    function request(action, extra) {
        if (op || demo)
            return;
        notice = '';
        op = action;
        client.request(Object.assign({
            op: action,
            api: cfg.api,
            memoryOnly: memoryOnly,
            session: session || temporaryId || cfg.sessionId
        }, extra || {}));
    }
    function refresh() {
        if (op)
            return;
        if (demo) {
            runs = samples.runs;
            updated = 'Sample data';
            return;
        }
        if (!connected)
            return;
        if (!selected.length) {
            runs = [];
            updated = '';
            return;
        }
        request('snapshot', {
            projects: selected.map(p => p.id)
        });
    }
    function showRun(r) {
        current = r;
        details = {};
        if (demo) {
            details = {
                policy: r.id === 22 ? 'Failed' : 'Passed',
                cost: r.id === 18 ? ['USD', 120, 165, 45] : null
            };
            return;
        }
        if (r.id)
            request('context', {
                job: r.id
            });
    }
    function setSelection(projects, include) {
        const list = Model.selection(selected, projects, include);
        cfg.watchlist = JSON.stringify(list);
        runs = runs.filter(r => list.some(x => x.id === r.project));
    }
    function cancelLogin() {
        client.cancel();
        notice = "";
        op = "";
        session = "";
    }
    function accessDenied(value) {
        if (value && !denied)
            client.notify(Model.message('403'));
        denied = value;
    }
    function clearSession() {
        denied = false;
        temporaryId = '';
        temporaryExpiry = '';
        cfg.sessionId = '';
        cfg.expiry = '';
        session = '';
        catalog = [];
        runs = [];
        issues = [];
        updated = '';
        navigate();
        preferences = false;
        settings = true;
    }
    function signIn(api, web) {
        const base = api.trim().replace(/\/+$/, '');
        const ui = web.trim().replace(/\/+$/, '') || base.replace(/\/api$/, '');
        if (![base, ui].every(s => /^https:\/\/[^\s@?#%\\]+$/.test(s))) {
            notice = Model.message('url');
            return;
        }
        if (cfg.api !== base)
            cfg.watchlist = '[]';
        cfg.api = base;
        cfg.web = ui;
        session = client.newSession();
        request('login');
    }
    Native.WatchClient {
        id: client
        onProgress: stage => {
            if (stage === 'wallet')
                root.notice = 'Waiting for KWallet. Check for an unlock prompt.'
            else if (stage === 'browser')
                root.notice = 'Finish sign-in in the browser on this KDE desktop.'
            else
                root.notice = 'Checking the Terrakube login endpoint…'
        }
        onCompleted: result => {
            root.notice = '';
            const action = root.op;
            root.op = '';
            if (result.error) {
                if (action === 'context' && !['401', 'expired'].includes(result.error)) {
                    root.details = { error: result.error };
                    if (result.error === '403')
                        root.accessDenied(true);
                    return;
                }
                root.notice = Model.message(result.error);
                if (['401', 'expired'].includes(result.error)) {
                    root.clearSession();
                    client.notify(root.notice);
                } else if (result.error === '403') {
                    if (action === 'snapshot') {
                        root.runs = [];
                        root.navigate();
                    }
                    root.accessDenied(true);
                }
                return;
            }
            if (action === 'logout') {
                root.clearSession();
                return;
            }
            if (action === 'login') {
                if (root.memoryOnly) {
                    root.temporaryExpiry = String(result.expires);
                    root.temporaryId = root.session;
                } else {
                    root.cfg.expiry = String(result.expires);
                    root.cfg.sessionId = root.session;
                }
                root.session = '';
                root.preferences = false;
                root.settings = true;
                root.request('catalog');
                return;
            }
            if (action === 'catalog')
                root.catalog = result.projects;
            if (action === 'context')
                root.details = result.details;
            if (action === 'snapshot') {
                const latest = result.runs.map(r => Object.assign({}, r, {
                        state: Model.status(r.state)
                    }));
                if (root.updated && root.cfg.notify && latest.some(r => ['Failed', 'Approval'].includes(r.state) && !root.runs.some(old => old.wid === r.wid && old.id === r.id && old.state === r.state)))
                    client.notify('A workspace needs attention.');
                root.issues = result.blocked.concat(result.unavailable, result.rejected);
                if (root.issues.length)
                    root.notice = 'Some projects are unavailable. Review your watchlist.';
                if (result.blocked.length && root.issues.length)
                    root.notice = Model.message('403');
                if (root.current) {
                    const r = latest.find(x => x.wid === root.current.wid && x.project === root.current.project);
                    if (!r || root.current.id !== r.id)
                        root.current = null;
                    else
                        root.current = r;
                }
                root.runs = latest;
                root.updated = Qt.formatTime(new Date(), 'hh:mm:ss');
                if (root.current && root.current.id && !root.issues.length)
                    root.showRun(root.current);
            }
            if (action === 'snapshot' || action === 'catalog')
                root.accessDenied(!!result.denied);
            if (result.denied)
                root.notice = Model.message('403');
        }
    }
    Timer {
        running: root.connected && !root.demo && root.cfg.interval > 0 && !root.settings && !root.op
        repeat: true
        interval: (root.cfg.live && root.activeJobs ? Math.min(15, root.cfg.interval) : root.cfg.interval) * 1000
        onTriggered: root.refresh()
    }
    Timer {
        running: root.connected && !root.demo
        interval: 10000
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!root.op && Number(root.expiry) <= Date.now() / 1000) {
            client.notify(Model.message('expired'));
            root.request('logout');
            root.clearSession();
        }
    }
    Component.onCompleted: {
        settings = !demo && (!connected || !selected.length);
        if (connected && settings)
            request('catalog');
        else
            refresh();
    }
    compactRepresentation: MouseArea {
        implicitWidth: K.Units.iconSizes.medium
        implicitHeight: K.Units.iconSizes.medium
        onClicked: root.expanded = !root.expanded
        Image {
            anchors.fill: parent
            anchors.margins: 2
            source: '../images/terrakube.svg'
            fillMode: Image.PreserveAspectFit
        }
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            radius: 9
            height: 18
            width: Math.max(18, num.implicitWidth + 6)
            color: '#bd334d'
            visible: root.count > 0
            PC.Label {
                id: num
                anchors.centerIn: parent
                color: 'white'
                font.pixelSize: 12
                text: root.count
            }
        }
    }
    fullRepresentation: Dashboard {
        watch: root
    }
}
