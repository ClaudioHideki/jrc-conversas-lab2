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

  updateRoom(accountId, meetingId, data) {
    return axios.patch(`${this.urlForAccount(accountId)}/${meetingId}`, data);
  }

  removeRoom(accountId, meetingId) {
    return axios.delete(`${this.urlForAccount(accountId)}/${meetingId}`);
  }

  getModeratorInvite(accountId, meetingId) {
    return axios.get(
      `${this.urlForAccount(accountId)}/${meetingId}/moderator_invite`
    );
  }

  createModeratorInvite(accountId, meetingId, validHours) {
    return axios.post(
      `${this.urlForAccount(accountId)}/${meetingId}/moderator_invite`,
      {
        valid_hours: validHours,
      }
    );
  }

  revokeModeratorInvite(accountId, meetingId) {
    return axios.delete(
      `${this.urlForAccount(accountId)}/${meetingId}/moderator_invite`
    );
  }

  start(accountId, meetingId) {
    const accountUrl = this.urlForAccount(accountId);
    return axios.post(`${accountUrl}/${encodeURIComponent(meetingId)}/start`);
  }
}

export default new JrcMeetingsAPI();
