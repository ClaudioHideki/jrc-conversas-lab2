import { describe, expect, it } from 'vitest';
import {
  requiresConfigurationOrigin,
  validConfigurationOrigin,
} from '../configurationOriginPresentation';

const source = () => ({
  module_key: 'contact_center',
  event_key: 'unit_configuration',
  resource_type: 'JrcContactCenter::Unit',
  origin: {
    kind: 'contact_center_configuration',
    audit_event_id: 29,
    audit_sha256: 'a'.repeat(64),
    configuration_revision: 'b'.repeat(64),
    local_only: true,
    provider_confirmed: false,
  },
});
describe('physical configuration evidence in the native Central detail', () => {
  it('accepts the immutable native receipt without equating approval and PABX application', () => {
    expect(validConfigurationOrigin(source())).toBe(true);
  });

  it.each([
    { audit_event_id: 0 },
    { audit_event_id: '29' },
    { audit_sha256: '' },
    { configuration_revision: 'borrowed' },
    { local_only: false },
    { provider_confirmed: true },
    { kind: 'contact_center_pause' },
  ])('rejects invalid configuration proof %j', patch => {
    const request = source();
    request.origin = { ...request.origin, ...patch };
    expect(validConfigurationOrigin(request)).toBe(false);
  });

  it('requires the physical model for the selected origin and preserves unrelated sources', () => {
    const request = source();
    expect(
      validConfigurationOrigin({
        ...request,
        resource_type: 'JrcContactCenter::Queue',
      })
    ).toBe(false);
    expect(
      requiresConfigurationOrigin({ ...request, event_key: 'pause' })
    ).toBe(false);
    expect(requiresConfigurationOrigin({ ...request, module_key: 'crm' })).toBe(
      false
    );
  });
});
