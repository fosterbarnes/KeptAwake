//
//  KYASleepWakeTimer.m
//  KeepingYouAwake
//
//  Created by Marcel Dierkes on 07.11.14.
//  Copyright (c) 2014 Marcel Dierkes. All rights reserved.
//

#import <KYASleepWakeTimer/KYASleepWakeTimer.h>
#import <KYACommon/KYACommon.h>
#import <IOKit/pwr_mgt/IOPMLib.h>

/// How often user activity is declared while the display is kept awake.
/// Must be shorter than the shortest screen saver delay (1 minute).
static NSTimeInterval const KYAUserActivityInterval = 30.0;

NSTimeInterval const KYASleepWakeTimeIntervalIndefinite = 0;

@interface KYASleepWakeTimer ()
@property (copy, nonatomic, readwrite) NSDate *fireDate;
@property (nonatomic, readwrite) NSTimeInterval scheduledTimeInterval;
@property (nonatomic) NSTask *caffeinateTask;
@property (nonatomic, nullable) NSTimer *userActivityTimer;
@property (nonatomic) IOPMAssertionID userActivityAssertionID;
@property (nonatomic) os_log_t log;
@end

@implementation KYASleepWakeTimer

- (instancetype)init
{
    self = [super init];
    if(self)
    {
        // Terminate all remaining tasks on app quit
        AutoWeak weakSelf = self;
        Auto center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:NSApplicationWillTerminateNotification
                            object:nil
                             queue:nil
                        usingBlock:^(NSNotification *note) {
            [weakSelf invalidate];
        }];
        
        self.log = KYALogCreateWithCategory("SleepWakeTimer");
    }
    return self;
}

- (void)dealloc
{
    [self invalidate];
}

#pragma mark - Scheduling

- (void)scheduleWithTimeInterval:(NSTimeInterval)timeInterval completion:(KYASleepWakeTimerCompletionBlock)completion
{
    os_log(self.log, "%{public}@ will activate with time interval %{public}@.", self, @(timeInterval));
    
    Auto delegate = self.delegate;
    if([self.delegate respondsToSelector:@selector(sleepWakeTimer:willActivateWithTimeInterval:)])
    {
        [delegate sleepWakeTimer:self willActivateWithTimeInterval:timeInterval];
    }
    
    if(completion)
    {
        self.completionBlock = completion;
    }

    // Set the fireDate
    self.scheduledTimeInterval = timeInterval;
    if(timeInterval != KYASleepWakeTimeIntervalIndefinite)
    {
        self.fireDate = [NSDate dateWithTimeIntervalSinceNow:timeInterval];
    }

    // Spawn caffeinate
    [self spawnCaffeinateTaskForTimeInterval:timeInterval];
}

- (void)invalidate
{
    self.fireDate = nil;
    self.scheduledTimeInterval = KYASleepWakeTimeIntervalIndefinite;
    [self terminateCaffeinateTask];
}

- (BOOL)isScheduled
{
    if(self.caffeinateTask && [self.caffeinateTask isRunning])
    {
        return YES;
    }

    return NO;
}

#pragma mark - Caffeinate Task Handling

- (void)spawnCaffeinateTaskForTimeInterval:(NSTimeInterval)timeInterval
{
    Auto defaults = NSUserDefaults.standardUserDefaults;
    Auto arguments = [NSMutableArray<NSString *> new];
    if([defaults kya_shouldAllowDisplaySleep])
    {
        [arguments addObject:@"-i"];
    }
    else
    {
        [arguments addObject:@"-di"];
    }

    if(timeInterval != KYASleepWakeTimeIntervalIndefinite)
    {
        [arguments addObject:[NSString stringWithFormat:@"-t %.f", timeInterval]];
    }

    [arguments addObject:[NSString stringWithFormat:@"-w %i",
                          NSProcessInfo.processInfo.processIdentifier]];

    [self willChangeValueForKey:@"scheduled"];
    self.caffeinateTask = [NSTask launchedTaskWithLaunchPath:@"/usr/bin/caffeinate"
                                                   arguments:[arguments copy]];

    // Termination Handler
    AutoWeak weakSelf = self;
    self.caffeinateTask.terminationHandler = ^(NSTask *task) {
        [weakSelf terminateWithForce:NO];
    };
    [self didChangeValueForKey:@"scheduled"];

    // caffeinate -d keeps the display on, but the screen saver (and the
    // lock that follows it) still starts on the user idle timer. Declaring
    // user activity periodically resets that timer while we are active.
    if(![defaults kya_shouldAllowDisplaySleep] && [defaults kya_shouldPreventScreenSaver])
    {
        [self startDeclaringUserActivity];
    }
}

#pragma mark - User Activity

- (void)startDeclaringUserActivity
{
    [self stopDeclaringUserActivity];
    [self declareUserActivity];

    AutoWeak weakSelf = self;
    self.userActivityTimer = [NSTimer timerWithTimeInterval:KYAUserActivityInterval
                                                    repeats:YES
                                                      block:^(NSTimer *timer) {
        [weakSelf declareUserActivity];
    }];
    self.userActivityTimer.tolerance = 5.0;
    [NSRunLoop.mainRunLoop addTimer:self.userActivityTimer forMode:NSRunLoopCommonModes];
}

- (void)declareUserActivity
{
    IOPMAssertionID assertionID = self.userActivityAssertionID;
    IOReturn result = IOPMAssertionDeclareUserActivity(CFSTR("KeptAwake"),
                                                       kIOPMUserActiveLocal,
                                                       &assertionID);
    if(result == kIOReturnSuccess)
    {
        self.userActivityAssertionID = assertionID;
    }
    else
    {
        os_log_error(self.log, "Failed to declare user activity: %{public}d", result);
    }
}

- (void)stopDeclaringUserActivity
{
    [self.userActivityTimer invalidate];
    self.userActivityTimer = nil;

    if(self.userActivityAssertionID != kIOPMNullAssertionID)
    {
        IOPMAssertionRelease(self.userActivityAssertionID);
        self.userActivityAssertionID = kIOPMNullAssertionID;
    }
}

- (void)terminateCaffeinateTask
{
    self.caffeinateTask.terminationHandler = nil;
    [self.caffeinateTask terminate];

    [self terminateWithForce:YES];
}

- (void)terminateWithForce:(BOOL)forcedTermination
{
    if(NSThread.isMainThread)
    {
        [self stopDeclaringUserActivity];
    }
    else
    {
        AutoWeak weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            // Don't stop activity for a newer activation started meanwhile.
            if(!weakSelf.isScheduled)
            {
                [weakSelf stopDeclaringUserActivity];
            }
        });
    }

    [self willChangeValueForKey:@"scheduled"];
    self.caffeinateTask = nil;
    self.scheduledTimeInterval = KYASleepWakeTimeIntervalIndefinite;
    self.fireDate = nil;
    [self didChangeValueForKey:@"scheduled"];

    if(self.completionBlock)
    {
        AutoWeak weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.completionBlock(forcedTermination);
        });
    }
    
    dispatch_async(dispatch_get_main_queue(), ^{
        Auto delegate = self.delegate;
        if([delegate respondsToSelector:@selector(sleepWakeTimerDidDeactivate:)])
        {
            [delegate sleepWakeTimerDidDeactivate:self];
        }
    });
    
    os_log(self.log, "%{public}@ did deactivate.", self);
}

@end
