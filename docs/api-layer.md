# Data layer

The app has one backend: Supabase.

```
blocs -> repository interfaces (lib/data/repositories.dart)
      -> Supabase repositories (lib/data/remote/)
```

`lib/data/backend.dart` hands each bloc its repository. Tests swap in fakes
through `Backend.sources`; `test/flutter_test_config.dart` does this for every
test file. The fake is a Retrofit client talking to an in-process server, kept
under `test/support/`, so no test touches the network.
