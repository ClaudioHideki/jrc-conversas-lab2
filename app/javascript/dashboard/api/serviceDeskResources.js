/* global axios */
import { canonicalId } from '../routes/dashboard/serviceDesk/helpers/access';
const id = value => {
  const result = canonicalId(value);
  if (!result) throw new TypeError('Invalid identifier');
  return result;
};
const base = account =>
  `/api/v1/accounts/${id(account)}/jrc_service_desk/resources`;
const options = signal => ({ signal, timeout: 30000 });

export default {
  assetFiles: (account, resource, signal) =>
    axios
      .get(`${base(account)}/${id(resource)}/asset_files`, options(signal))
      .then(response => response.data),
  addAssetFile: (account, resource, field, file, signal) => {
    const body = new FormData();
    body.append('field', field);
    body.append('file', file);
    return axios.post(
      `${base(account)}/${id(resource)}/asset_files`,
      body,
      options(signal)
    );
  },
  downloadAssetFile: (account, resource, file, signal) =>
    axios
      .get(`${base(account)}/${id(resource)}/asset_files/${id(file)}`, {
        ...options(signal),
        responseType: 'blob',
      })
      .then(response => response.data),
  importBatches: (account, unit, signal) =>
    axios
      .get(`${base(account)}/import/batches`, {
        ...options(signal),
        params: { unit_id: id(unit) },
      })
      .then(result => result.data),
  reverseImport: (account, unit, batch, signal) =>
    axios
      .post(
        `${base(account)}/import/batches/${id(batch)}/reverse`,
        { unit_id: id(unit) },
        options(signal)
      )
      .then(result => result.data),
  importAssets: (account, unit, file, mapping, signal) => {
    const data = new FormData();
    data.append('unit_id', id(unit));
    data.append('file', file);
    if (mapping?.reconcile) data.append('reconcile', 'true');
    if (mapping && mapping.operation !== 'jrc') {
      data.append('digest', mapping.digest);
      data.append('mappings', JSON.stringify(mapping.sheets));
    }
    return axios
      .post(
        `${base(account)}/import/${mapping?.operation || 'preview'}`,
        data,
        {
          ...options(signal),
          timeout: 60000,
        }
      )
      .then(result => result.data);
  },
  categories: (account, unit, signal) =>
    axios
      .get(`${base(account)}/categories`, {
        ...options(signal),
        params: { unit_id: id(unit) },
      })
      .then(result => result.data),
  saveCategory: (account, unit, row, category, signal) => {
    const url = `${base(account)}/categories`;
    const data = { unit_id: id(unit), category };
    return (
      row
        ? axios.patch(
            `${url}/${id(row.id)}`,
            {
              ...data,
              expected_lock_version: row.lock_version,
            },
            options(signal)
          )
        : axios.post(url, data, options(signal))
    ).then(result => result.data);
  },
  export: (account, query, signal) =>
    axios
      .get(`${base(account)}/export`, {
        ...options(signal),
        params: query,
        responseType: 'blob',
      })
      .then(result => {
        const type =
          query.file_format === 'xlsx'
            ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
            : 'text/csv';
        if (!String(result.headers['content-type']).startsWith(type))
          throw new TypeError('Invalid export response');
        return result.data;
      }),
  linkTickets: (account, unit, row, tickets, signal) =>
    axios
      .post(
        `${base(account)}/${id(row.id)}/tickets`,
        {
          unit_id: id(unit),
          ticket_ids: tickets.map(id),
          expected_lock_version: row.lock_version,
        },
        options(signal)
      )
      .then(result => result.data),
  moveStock: (account, unit, row, movement, key, signal) =>
    axios
      .post(
        `${base(account)}/${id(row.id)}/stock_movements`,
        {
          unit_id: id(unit),
          expected_lock_version: row.lock_version,
          movement,
        },
        { ...options(signal), headers: { 'Idempotency-Key': key } }
      )
      .then(result => result.data),
  unlinkTicket: (account, unit, row, ticket, signal) =>
    axios
      .delete(`${base(account)}/${id(row.id)}/tickets/${id(ticket)}`, {
        ...options(signal),
        data: { unit_id: id(unit), expected_lock_version: row.lock_version },
      })
      .then(result => result.data),
  list: (account, query, signal) =>
    axios
      .get(base(account), { ...options(signal), params: query })
      .then(result => result.data),
  read: (account, resource, signal) =>
    axios
      .get(`${base(account)}/${id(resource)}`, options(signal))
      .then(result => result.data),
  create: (account, unit, resource, key, signal) =>
    axios
      .post(
        base(account),
        { unit_id: id(unit), resource },
        { ...options(signal), headers: { 'Idempotency-Key': key } }
      )
      .then(result => result.data),
  update: (account, unit, row, resource, signal) =>
    axios
      .patch(
        `${base(account)}/${id(row.id)}`,
        {
          unit_id: id(unit),
          resource,
          expected_lock_version: row.lock_version,
        },
        options(signal)
      )
      .then(result => result.data),
  archive: (account, unit, row, signal) =>
    axios
      .delete(`${base(account)}/${id(row.id)}`, {
        ...options(signal),
        data: { unit_id: id(unit), expected_lock_version: row.lock_version },
      })
      .then(result => result.data),
};
