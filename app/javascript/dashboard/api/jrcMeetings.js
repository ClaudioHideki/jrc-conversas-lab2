/* global axios */

import ApiClient from './ApiClient';

class JrcMeetingsAPI extends ApiClient {
  constructor() {
    super('jrc_meetings', { accountScoped: true });
  }

  list(accountId) {
    return axios.get(this.urlForAccount(accountId));
  }

  createMeeting(accountId, data) {
    return axios.post(this.urlForAccount(accountId), data);
  }

  start(accountId, meetingId) {
    const accountUrl = this.urlForAccount(accountId);
    return axios.post(`${accountUrl}/${encodeURIComponent(meetingId)}/start`);
  }
}

export default new JrcMeetingsAPI();
