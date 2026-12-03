component extends="mxunit.framework.TestCase" {

    function testConcurrentSingleton() {
        checkConcurrentLookups( "singleton", "singleton" );
    }

    function testConcurrentSingletonAlias() {
        checkConcurrentLookups( "singleton", "singletonAlias" );
    }

    function testConcurrentRootsSharingSingleton() {
        checkConcurrentLookups( "firstRoot", "secondRoot" );
    }

    private void function checkConcurrentLookups( string firstName, string secondName ) {
        var factory = new framework.ioc( "" );
        factory.declareBean( "singleton", "tests.concurrentSingleton.singleton" );
        factory.addAlias( "singletonAlias", "singleton" );
        factory.declareBean( "firstRoot", "tests.concurrentSingleton.root" );
        factory.declareBean( "secondRoot", "tests.concurrentSingleton.root", false );
        factory.addBean( "dependency", { } );
        var first = "iocFirst" & replace( createUUID(), "-", "", "all" );
        var second = "iocSecond" & replace( createUUID(), "-", "", "all" );
        var race = {
            factory = factory,
            constructions = 0,
            lookingUp = false,
            stateLock = first & "State",
            releaseLock = first & "Release"
        };
        request.singletonRace = race;
        try {
            try {
                lock name=race.releaseLock type="exclusive" timeout="15" {
                    thread name=first beanName=firstName {
                        thread.bean = request.singletonRace.factory.getBean( attributes.beanName );
                    }
                    assertTrue( waitForRaceState( race, "constructions" ),
                                "The first lookup never entered singleton construction" );
                    thread name=second beanName=secondName {
                        lock name=request.singletonRace.stateLock type="exclusive" timeout="5" {
                            request.singletonRace.lookingUp = true;
                        }
                        thread.bean = request.singletonRace.factory.getBean( attributes.beanName );
                    }
                    assertTrue( waitForRaceState( race, "lookingUp" ), "The second lookup never started" );
                    // The second lookup can finish while the first construction is paused only without the fix.
                    thread action="join" name=second timeout=2000;
                }
            } finally {
                if ( structKeyExists( cfthread, first ) ) {
                    thread action="join" name=first timeout=10000;
                }
                if ( structKeyExists( cfthread, second ) ) {
                    thread action="join" name=second timeout=10000;
                }
            }

            assertEquals( "COMPLETED", cfthread[ first ].status );
            assertEquals( "COMPLETED", cfthread[ second ].status );
            var firstBean = cfthread[ first ].bean;
            var secondBean = cfthread[ second ].bean;
            if ( firstName == "firstRoot" ) {
                firstBean = firstBean.singleton;
                secondBean = secondBean.singleton;
            }
            var cachedBean = factory.getBean( "singleton" );
            var dependency = factory.getBean( "dependency" );
            assertTrue( structKeyExists( cachedBean, "dependency" ), "The cached singleton is unwired" );
            assertSame( dependency, cachedBean.dependency );
            assertTrue( structKeyExists( firstBean, "dependency" ), "The first lookup returned an unwired singleton" );
            assertSame( dependency, firstBean.dependency );
            assertTrue( structKeyExists( secondBean, "dependency" ), "The second lookup returned an unwired singleton" );
            assertSame( dependency, secondBean.dependency );
            assertSame( firstBean, secondBean, "The lookups returned different singleton instances" );
            assertSame( firstBean, cachedBean, "The cached singleton differs from the first lookup" );
            assertEquals( 1, race.constructions );
        } finally {
            structDelete( request, "singletonRace" );
        }
    }

    private boolean function waitForRaceState( struct race, string key ) {
        var deadline = getTickCount() + 5000;
        while ( getTickCount() < deadline ) {
            lock name=race.stateLock type="readonly" timeout="5" {
                if ( race[ key ] ) return true;
            }
            sleep( 10 );
        }
        return false;
    }

}
