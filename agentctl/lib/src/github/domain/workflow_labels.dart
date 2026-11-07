/// Labels the workflow sets on chain PRs, and the spec-defect issue label.
const workflowLabels = {
  'agent:running': ('1D76DB', 'An agentctl chain run is in progress'),
  'agent:halted': ('D93F0B', 'The chain run halted and needs a human'),
  'agent:ready': ('0E8A16', 'The chain run finished; ready for review'),
  'agent:deferred': (
    'C5DEF5',
    'The chain run left review findings for the human reviewer',
  ),
  'agent:overridden': (
    'FBCA04',
    'A human replaced a gate verdict in this chain: review it harder',
  ),
  'spec-defect': ('B60205', 'The plan or requirements are wrong'),
  'amended': (
    '5319E7',
    'The plan-amender changed the spec after a spec_wrong ruling',
  ),
};
