# Background Task Debugging Guide

## Why Your Task Might Not Be Executing

### 0. **iOS Version Requirements**
- Background Tasks require iOS 13.0+
- BGTaskScheduler was introduced in iOS 13
- Make sure your device is running iOS 13 or later

### 1. **CRITICAL: Physical Device Required**
- Background tasks **DO NOT WORK** on iOS Simulator
- You **MUST** use a physical iPhone/iPad
- Connect device via cable or Wi-Fi to Xcode

### 2. **Force Immediate Execution (Testing Only)**

When device is connected to Xcode debugger, use these commands in Xcode's debug console:

```lldb
# Force task to execute immediately
e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"com.myapp.background-task.refresh"]

# Check if task is pending
e -l objc -- (void)[[BGTaskScheduler sharedScheduler] getPendingTaskRequestsWithCompletionHandler:^(NSArray<BGTaskRequest *> * _Nonnull taskRequests) { for (BGTaskRequest *request in taskRequests) { NSLog(@"Pending: %@", request); }}]

# Force task expiration (to test expiration handler)
e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateExpirationForTaskWithIdentifier:@"com.myapp.background-task.refresh"]
```

### 3. **Check Console Logs**

Look for these key messages in order:

1. `### Background task REGISTERED with identifier:` - At app launch
2. `### Handler STORED` - When you schedule
3. `### Task SCHEDULED successfully` - Confirms iOS accepted it
4. `### Background task TRIGGERED by iOS` - When task actually runs
5. `### HANDLER EXECUTED! Hello World!` - Your code ran

### 4. **Common Issues & Solutions**

| Issue | Solution |
|-------|----------|
| No "TRIGGERED" message | Use force execution command above |
| "Handler exists: false" | Handler not persisting - check static storage |
| Task never runs naturally | iOS needs: device not in use, battery > 20%, connected to power/Wi-Fi |
| Works once then stops | Make sure to reschedule after execution |

### 5. **iOS Natural Execution Requirements**

For iOS to run your task naturally (without forcing):
- App must be used regularly (not just installed)
- Device typically needs to be:
  - Locked/idle
  - Connected to power (or high battery)
  - Connected to Wi-Fi
  - Not in Low Power Mode
  
### 6. **Test Sequence**

1. Build and run on **physical device**
2. Schedule a task (10-30 seconds)
3. Press home button (app in background)
4. Lock the device
5. Wait... or use force command
6. Check Xcode console for logs

### 7. **Verification Steps**

Run this in console to verify setup:
```
# Check if your task is registered
po BGTaskScheduler.shared

# Check pending tasks (run after scheduling)
# Should show your task if scheduled correctly
```

### 8. **If Still Not Working**

1. Clean build folder (Shift+Cmd+K)
2. Delete app from device
3. Restart device
4. Reinstall app
5. Make sure device has available storage
6. Disable Low Power Mode
7. Check device logs in Console.app

## Quick Test Mode

For immediate testing, after scheduling a task:
1. Keep app in foreground
2. Open Xcode debug console
3. Paste: `e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"com.myapp.background-task.refresh"]`
4. Press Enter
5. Watch console for "HANDLER EXECUTED!"