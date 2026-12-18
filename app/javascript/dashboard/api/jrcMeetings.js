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
    return axios.post(
      `${this.urlForAccount(accountId)}/${meetingId}/moderator_invite`,
      {}
    );
  }

  setModeratorPin(accountId, meetingId, pin) {
    return axios.patch(
      `${this.urlForAccount(accountId)}/${meetingId}/moderator_invite`,
      {
        moderator_pin: pin,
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

  minutesRecordings(accountId, meetingId) {
    return axios.get(`${this.urlForAccount(accountId)}/${meetingId}/minutes_recordings`);
  }

  minutes(accountId, meetingId, recordId, generate = false) {
    const url = `${this.urlForAccount(accountId)}/${meetingId}/minutes/${recordId}`;
    return generate ? axios.post(url, { confirmed: true }) : axios.get(url);
  }

  minutesPdf(accountId, meetingId, recordId) {
    const url = `${this.urlForAccount(accountId)}/${meetingId}/minutes/${recordId}/pdf`;
    return axios.get(url, { responseType: 'blob' });
  }
}

export default new JrcMeetingsAPI();
