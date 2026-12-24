function demo() {
    const projects = [
        'app-services',
        'drift-detection',
        'eks-platform',
        'finops-workloads',
        'platform-data',
        'platform-foundation',
        'sandbox-chaos',
    ].map((name, i) => ({ name: name, org: 'simple-aws-emulator', id: 'sample:' + i }));
    const runs = [
        [22, 6, '10-chaos-opa-hard-fail', 'Failed'],
        [21, 6, '09-chaos-apply-fail', 'Running'],
        [20, 6, '08-chaos-plan-fail', 'Failed'],
        [19, 1, '14-drift-scheduled-custom', 'Completed'],
        [18, 3, '07-finops-cost-demo', 'Completed'],
        [17, 4, '04-platform-rds', 'Failed'],
        [16, 4, '02-platform-storage', 'Completed'],
        [15, 0, '06-app-ec2-service', 'Completed'],
        [14, 0, '03-app-workload', 'Completed'],
        [13, 2, '05-eks-core-cluster', 'Approval'],
        [12, 5, '01-platform-network', 'Completed'],
        [11, 1, '15-drift-auto-pause-error', 'Failed'],
        [6, 1, '13-drift-auto-remediate', 'Completed'],
        [4, 1, '12-drift-manual-remediate', 'Completed'],
        [null, 6, '11-chaos-approval-gate', 'Never executed'],
    ].map(([id, p, ws, state], i) => ({
        ws: ws,
        wid: String(i),
        id: id,
        state: state,
        project: projects[p].id,
        date: id ? new Date(Date.now() - (i + 1) * 60000).toISOString() : null,
        paused: id === 11,
        failures: id === 11 ? 5 : 0,
        drift: id === 4 ? 'drifted' : id === 6 || id === 19 ? 'clean' : null,
        driftPlan: id === 4 ? [1, 2, 0] : null,
        plan: id === 4 ? [1, 2, 0] : id === 13 ? [4, 0, 0] : id === 18 ? [6, 0, 0] : null,
        compliance: id === 22 ? 'NON_COMPLIANT' : 'COMPLIANT',
    }));
    return { projects: projects, runs: runs };
}
function status(s) {
    switch (s) {
        case 'waitingApproval':
            return 'Approval';
        case 'pending':
        case 'approved':
        case 'queue':
            return 'Queued';
        case 'NeverExecuted':
            return 'Never executed';
        case 'noChanges':
            return 'No changes';
        default:
            return s.charAt(0).toUpperCase() + s.slice(1);
    }
}
function match(r, key) {
    if (key === 'Drift') return r.paused || r.drift === 'drifted';
    if (key === 'Running') return r.state === 'Running' || r.state === 'Queued';
    if (key === 'Attention')
        return (
            match(r, 'Drift') ||
            r.compliance === 'NON_COMPLIANT' ||
            r.state === 'Failed' ||
            r.state === 'Approval'
        );
    return r.state === key;
}
function label(r, alerts) {
    if (alerts && r.paused) return 'Paused';
    if (alerts && r.drift === 'drifted') return 'Drifted';
    if (alerts && r.compliance === 'NON_COMPLIANT') return 'Policy';
    return r.state;
}
function counts(c) {
    return c ? '+' + c[0] + ' create    ~' + c[1] + ' update    −' + c[2] + ' destroy' : 'Plan unavailable';
}
function cost(d) {
    if (d.costError) return 'Estimation failed';
    if (!d.cost) return '';
    const [code, before, after, diff] = d.cost;
    const amount = (x) => (x == null ? '—' : x.toFixed(2));
    return (
        code +
        ' ' +
        amount(before) +
        ' → ' +
        amount(after) +
        ' / month' +
        (diff == null ? '' : '  (' + (diff > 0 ? '+' : '') + amount(diff) + ')')
    );
}
function message(e) {
    return (
        {
            401: 'Sign in again. Terrakube rejected this session.',
            403: 'Access denied. Check project permissions.',
            expired: 'Session expired. Sign in again.',
            wallet: 'Unlock KWallet and try again.',
            broker: 'Check the API address and Terrakube login broker.',
            url: 'Enter valid HTTPS addresses.',
            cancelled: 'Browser sign-in failed or timed out.',
            graphql: 'Terrakube rejected the query.',
            ports: 'No supported local login port is available.',
            worker: 'The helper stopped or timed out.',
        }[e] || 'Could not load Terrakube data. Check the connection and TLS.'
    );
}
