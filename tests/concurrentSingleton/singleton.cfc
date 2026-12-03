component {

    if ( structKeyExists( request, "singletonRace" ) ) {
        lock name=request.singletonRace.stateLock type="exclusive" timeout="5" {
            request.singletonRace.constructions++;
            variables.firstConstruction = request.singletonRace.constructions == 1;
        }
        if ( variables.firstConstruction ) {
            lock name=request.singletonRace.releaseLock type="exclusive" timeout="15" {
                // Wait here before DI/1 can cache the first instance.
            }
        }
    }

    function setDependency( any dependency ) {
        this.dependency = dependency;
    }

}
