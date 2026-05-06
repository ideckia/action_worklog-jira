package;

using api.IdeckiaApi;
using StringTools;

import datetime.DateTime;

typedef Props = {
	@:editable("prop_url")
	var url:String;
	@:editable("prop_logs_directory")
	var logs_directory:String;
	@:editable("prop_user")
	var user:String;
	@:editable("prop_token")
	var token:String;
	@:editable("prop_notify_expiring_near", true)
	var notify_expiring_is_near:Bool;
	@:editable("prop_token_expiring_date", null)
	var token_expiring_date:String;
}

@:name("worklog-jira")
@:description("action_description")
@:localize("loc")
class WorklogJira extends IdeckiaAction {
	static inline var JIRA_REST_PATH = 'rest/api/3/issue';
	static inline var DONE_PREFIX = '[DONE] ';
	static inline var ERROR_PREFIX = '[ERROR] ';
	static var logStream:js.node.fs.WriteStream;
	static var encodedUserPass:String;

	override public function init(initialState:ItemState):js.lib.Promise<ItemState> {
		if (props.notify_expiring_is_near) {
			if (props.token_expiring_date == null) {
				core.dialog.error(Loc.dialog_expiring_date_missing_title.tr(), Loc.dialog_expiring_date_missing_body.tr());
			} else {
				final expirationDate = DateTime.fromString(props.token_expiring_date);

				if (DateTime.local().add(Month(1)) > expirationDate) {
					core.dialog.info(Loc.dialog_update_token_title.tr(), Loc.dialog_update_token_body.tr([props.token_expiring_date]));
				}
			}
		}

		props.url += (props.url.endsWith('/')) ? '' : '/';

		encodedUserPass = haxe.crypto.Base64.encode(haxe.io.Bytes.ofString('${props.user}:${props.token}'));

		return super.init(initialState);
	}

	public function execute(currentState:ItemState):js.lib.Promise<ActionOutcome> {
		return new js.lib.Promise((resolve, reject) -> {
			var time = DateTime.local().format('%F %T').replace(':', '.');
			var logFile = haxe.io.Path.join([props.logs_directory, '$time.log']);
			sys.io.File.saveContent(logFile, '');

			logStream = js.node.Fs.createWriteStream(logFile);
			logStream.on('error', (error) -> {
				trace('An error occured while writing to the file. Error: ${error.message}');
			});

			for (wl in sys.FileSystem.readDirectory(props.logs_directory)) {
				try {
					if (wl.startsWith('worklog_'))
						manageTasks(haxe.io.Path.join([props.logs_directory, wl]));
				} catch (e:haxe.Exception) {
					log('Error managing [$wl] file tasks. $e');
				}
			}

			resolve(new ActionOutcome({state: currentState}));
		});
	}

	function manageTasks(worklogFile:String) {
		var doneTasks = 0;
		var allTasks = 0;
		var worklogData = WorklogUtils.parse(worklogFile);

		inline function addDone() {
			doneTasks++;
			if (doneTasks == allTasks) {
				WorklogUtils.saveToFile(worklogFile, worklogData);
				core.dialog.info(Loc.tasks_processed_title.tr(), Loc.tasks_processed_body.tr());
			}
		}
		var hour = 'T08:00:00.000+0000';

		for (dayData in worklogData) {
			for (task in dayData.tasks) {
				if (task.work == null || task.work.startsWith(DONE_PREFIX) || task.work.startsWith(ERROR_PREFIX))
					continue;
				allTasks++;
				existsTask(task.work).then(exists -> {
					var logTaskId = '[${dayData.day}/${task.work}]';
					if (exists) {
						log('$logTaskId does exist, creating worklog in Jira.');
						addTaskWorklog(task.work, task.description, dayData.day + hour, task.time).then((_) -> {
							log('$logTaskId: ${task.time} hours added.');
							task.work = DONE_PREFIX + task.work;
							addDone();
						}).catchError(e -> {
							log('$logTaskId: Error when "addTaskWorklog": $e');
							task.work = ERROR_PREFIX + task.work;
							addDone();
						});
					} else {
						log('$logTaskId issue does not exist in Jira.');
						task.work = ERROR_PREFIX + task.work;
						addDone();
					}
				}).catchError(e -> {
					log('[${dayData.day}/${task.work}] Error when "existsTask": $e');
					task.work = ERROR_PREFIX + task.work;
					addDone();
				});
			}
		}
	}

	function existsTask(taskId:String):js.lib.Promise<Bool> {
		return new js.lib.Promise((resolve, reject) -> {
			var http = createHttp(taskId);
			http.onError = reject;
			http.onData = (data) -> {
				var error:{errorMessages:Array<String>, errors:Any} = haxe.Json.parse(data);
				resolve(error.errorMessages == null);
			};
			http.request();
		});
	}

	function addTaskWorklog(taskId:String, description:String, day:String, ?time:DateTime):js.lib.Promise<Bool> {
		return new js.lib.Promise((resolve, reject) -> {
			if (time == null) {
				reject('[$taskId] "time" is null.');
				return;
			}

			var http = createHttp(taskId);
			var seconds = time.getTime();
			http.setPostData(haxe.Json.stringify({
				started: day,
				timeSpentSeconds: seconds,
				comment: description
			}));
			http.onError = reject;
			http.onData = (_) -> {
				resolve(true);
			}
			http.request(true);
		});
	}

	function createHttp(taskId:String) {
		var endpoint = '${props.url}$JIRA_REST_PATH/$taskId/worklog';
		var http = new haxe.Http(endpoint);
		http.addHeader('Authorization', 'Basic $encodedUserPass');
		http.addHeader("Content-type", "application/json");
		return http;
	}

	function log(v:Dynamic, ?info:haxe.PosInfos) {
		var time = DateTime.local().format('%F %T');
		var filePath = info.fileName;
		var filename = StringTools.replace(filePath.substr(filePath.lastIndexOf('/') + 1), '.hx', '');
		var text = '$time [$filename.${info.methodName}:${info.lineNumber}]: $v';
		logStream.write(text + '\n');
	}
}
