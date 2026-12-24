function check(value) {
    if (!value) throw new Error('Assertion failed');
}
function page(nodes) {
    return { edges: nodes.map((node) => ({ node })), pageInfo: { totalRecords: nodes.length } };
}
const ws = {
    id: 'w',
    name: 'Bucket',
    driftStatus: 'drifted',
    driftAdd: 1,
    driftChange: 2,
    driftDestroy: 0,
    project: page([{ id: 'p' }]),
    job: page([{ id: 42, status: 'completed', planAdd: 0, planChange: 0, planDestroy: 0 }]),
};
const org = {
    id: 'o',
    name: 'Demo',
    workspace: page([ws]),
    project: page([{ id: 'p', name: 'Cloud' }]),
    unassigned: page([{}]),
};
const send = () => ({ data: { organization: page([org]) } });
check(execute({ op: 'catalog' }, send).projects.length === 2);
const result = execute({ op: 'snapshot', projects: ['o:p'] }, send);
check(result.runs[0].id === '42' && result.runs[0].driftPlan.join() === '1,2,0');
check(result.runs[0].plan.join() === '0,0,0');
check(execute({ op: 'context', job: '../bad' }, send).error === 'response');
check(
    execute({ op: 'context', job: 1 }, () => ({ infracost: { totalMonthlyCost: '0' } })).details.cost[2] ===
        0,
);
check(
    execute({ op: 'snapshot', projects: ['o:p'] }, () => {
        throw new Failure('403');
    }).blocked.length === 1,
);
check(
    execute({ op: 'catalog' }, () => {
        throw new Failure('401');
    }).error === '401',
);
const details = data => execute({ op: 'context', job: '4' }, () => data).details;
check(Object.keys(details({})).length === 0);
check(details({ policyEvaluation: { status: 'PASSED' } }).policy === 'PASSED');
check(details({ structuredOutputStatus: { state: 'PENDING' } }).pending);
check(details({ 'infracost/example': { totalMonthlyCost: '15' } }).cost[2] === 15);
check(details({ infracostSteps: { first: { status: 'ERROR' } } }).costError);
check(execute({ op: 'context', job: '4' }, () => null).error === 'response');
true;
