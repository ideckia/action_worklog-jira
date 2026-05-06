# Action for [ideckia](https://ideckia.github.io/): worklog-Jira

## Description

Add worklogs to Jira from ideckia's worklog format

## Properties

| Name | Type | Description | Shared | Default | Possible values |
| ----- |----- | ----- | ----- | ----- | ----- |
| url | text | Base URL of Jira instance | false | null | [] |
| logs_directory | text | What is the directory where the log files are stored? | false | null | [] |
| user | text | Jira username | false | null | [] |
| token | text | Jira token | false | null | [] |
| notify_expiring_is_near | boolean | Show a notification when the expiring date of the token is in less than a month | false | null | [] |
| token_expiring_date | text | Jira token expiring date (YYYY-MM-DD format). This field is mandatory if 'notifiy_expiring_is_near' is checked. | false | null | [] |

## On single click

Reads the logs from `logs_directory` and add them to Jira worklogs.

## On long press

Does nothing

## Localizations

The localizations are stored in `loc` directory. A JSON for each locale.

## Test the action

There is a script called `test_action.js` to test the new action. Set the `props` variable in the script with the properties you want and run this command:

```
node test_action.js
```

## Example in layout file

```json
{
    "text": "Worklog-jira example",
    "bgColor": "00ff00",
    "actions": [
        {
            "name": "worklog-jira",
            "props": {
                "url": "https://domain.atlassian.net/",
                "logs_directory": "/path/to/worklog",
                "user": "my@mail.com",
                "token": "JIRA_TOKEN",
                "token_expiring_date": "2030-04-29",
                "notify_expiring_is_near": true
            }
        }
    ]
}
```
